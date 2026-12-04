import SwiftUI
import Security

// MARK: - Slimme weeklijst met Claude
//
// Claude zoekt (web search) de folders/promoties van deze week bij jouw supermarkten en maakt een
// gevarieerde, eiwitrijke weeklijst binnen je budget. Roept de Claude API rechtstreeks aan met je
// eigen API-sleutel (raw HTTP: Swift heeft geen officiële Anthropic SDK). De sleutel staat in de iOS-sleutelhanger.
//
// Kosten per lijst (indicatie): web search $0,01 per zoekopdracht (max. 6) + tokens.
// Claude Opus 5.5 ± $0,25–0,40 · Claude Sonnet 5.5 ± $0,12–0,20 · Claude Haiku 5.5 ± $0,07.

// MARK: Sleutelhanger

enum KeychainStore {
    private static let service = "FitLog"
    private static let account = "anthropic-api-key"

    static func read() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func save(_ key: String) {
        delete()
        let attributes: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
            kSecValueData as String: Data(key.utf8),
        ]
        SecItemAdd(attributes as CFDictionary, nil)
    }

    static func delete() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}

// MARK: Instellingen en resultaat

struct ClaudeModelOption: Identifiable, Hashable {
    let id: String
    let name: String
    let cost: String
}

struct SmartListSettings: Codable, Equatable {
    var model = "claude-haiku-5-5"
    var budget: Double = 50
    var stores: [String] = ["Aldi", "Lidl", "Colruyt", "Delhaize"]
    var city = ""
    var country = "BE"
    var theme = "Verras me"
    var exam = false
    var wishes = ""

    static let models = [
        ClaudeModelOption(id: "claude-haiku-5-5", name: "Claude Haiku 5.5 (goedkoopst)", cost: "± €0,07 per lijst"),
        ClaudeModelOption(id: "claude-sonnet-5-5", name: "Claude Sonnet 5.5", cost: "± €0,12–0,20 per lijst"),
        ClaudeModelOption(id: "claude-opus-5-5", name: "Claude Opus 5.5 (slimst)", cost: "± €0,25–0,40 per lijst"),
    ]
    static let allStores = ["Aldi", "Lidl", "Colruyt", "Delhaize", "Albert Heijn", "Carrefour", "Jumbo", "Okay"]
    static let themes = ["Verras me", "Aziatisch", "Mexicaans", "Italiaans", "Midden-Oosten", "Belgisch/Hollands", "Indiaas", "Grieks"]

    static func load() -> SmartListSettings {
        guard let raw = UserDefaults.standard.data(forKey: "smartListSettings"),
              let s = try? JSONDecoder().decode(SmartListSettings.self, from: raw) else { return SmartListSettings() }
        return s
    }

    func save() {
        if let raw = try? JSONEncoder().encode(self) { UserDefaults.standard.set(raw, forKey: "smartListSettings") }
    }
}

struct SmartItem: Codable, Identifiable, Hashable {
    var id = UUID().uuidString
    var name: String
    var amount: String
    var store: String
    var priceEur: Double
    var promo: String
    var category: String
}

/// Eén dag uit het weekmenu.
struct SmartDay: Codable, Identifiable, Hashable {
    var id = UUID().uuidString
    var day: String
    var breakfast: String
    var lunch: String
    var dinner: String
    var snack: String
    var kcal: Double
    var proteinG: Double
    var howTo: String
}

struct SmartPlan: Codable, Identifiable {
    var id = UUID().uuidString
    var created = Date()
    var weekLabel: String
    var theme: String
    var totalEur: Double
    var items: [SmartItem]
    var days: [SmartDay]
    var tips: String
    var model: String
    var searches: Int
}

enum SmartPlanHistory {
    static func load() -> [SmartPlan] {
        guard let raw = UserDefaults.standard.data(forKey: "smartPlans"),
              let plans = try? JSONDecoder().decode([SmartPlan].self, from: raw) else { return [] }
        return plans
    }

    static func add(_ plan: SmartPlan) {
        let plans = Array(([plan] + load()).prefix(6))
        if let raw = try? JSONEncoder().encode(plans) { UserDefaults.standard.set(raw, forKey: "smartPlans") }
    }
}

// MARK: Claude API (raw HTTP)

enum ClaudeError: LocalizedError {
    case noKey, http(Int, String), refusal, noPlan, truncated

    var errorDescription: String? {
        switch self {
        case .noKey: return "Vul eerst je Claude API-sleutel in."
        case .http(401, _): return "De API-sleutel klopt niet. Controleer hem in de Claude Console."
        case .http(402, _), .http(403, _): return "Geen tegoed of geen toegang. Kijk bij Billing in de Claude Console."
        case .http(429, _): return "Even te veel verzoeken. Probeer het over een minuutje opnieuw."
        case .http(let code, _) where code >= 500: return "Claude is even overbelast (\(code)). Probeer het later opnieuw."
        case .http(let code, let message): return "Fout \(code): \(message)"
        case .refusal: return "Claude wilde deze vraag niet beantwoorden. Pas je wensen aan en probeer opnieuw."
        case .noPlan: return "Claude gaf geen lijst terug. Probeer het opnieuw."
        case .truncated: return "Het antwoord werd te lang. Probeer het opnieuw."
        }
    }
}

enum ClaudeShopping {
    private static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    static let categories = Shopping.categories
    /// Index = Calendar-weekdag − 1 (0 = zondag), zoals profile.gymDays.
    static let weekdayNames = ["Zondag", "Maandag", "Dinsdag", "Woensdag", "Donderdag", "Vrijdag", "Zaterdag"]
    static let dayNames = ["Maandag", "Dinsdag", "Woensdag", "Donderdag", "Vrijdag", "Zaterdag", "Zondag"]

    private static func field(_ type: String, _ description: String) -> [String: Any] {
        ["type": type, "description": description]
    }

    private static var planTool: [String: Any] {
        var itemProps: [String: Any] = [:]
        itemProps["name"] = field("string", "Productnaam zoals in de winkel")
        itemProps["amount"] = field("string", "Hoeveelheid, bv. '1 kg' of '2 × 500 g'")
        itemProps["store"] = field("string", "Winkel waar je dit koopt")
        itemProps["price_eur"] = field("number", "Verwachte prijs in euro voor deze hoeveelheid")
        itemProps["promo"] = field("string", "Folderactie van deze week, bv. '1+1 gratis'; lege string als er geen actie is")
        let categoryEnum: [String: Any] = ["type": "string", "enum": categories]
        itemProps["category"] = categoryEnum

        let item: [String: Any] = [
            "type": "object",
            "additionalProperties": false,
            "required": ["name", "amount", "store", "price_eur", "promo", "category"],
            "properties": itemProps,
        ]
        let itemsArray: [String: Any] = ["type": "array", "items": item]
        var dayProps: [String: Any] = [:]
        let dayEnum: [String: Any] = ["type": "string", "enum": dayNames]
        dayProps["day"] = dayEnum
        dayProps["breakfast"] = field("string", "Ontbijt, kort (bv. 'Skyr met havermout en banaan')")
        dayProps["lunch"] = field("string", "Lunch, kort")
        dayProps["dinner"] = field("string", "Avondeten, kort")
        dayProps["snack"] = field("string", "Tussendoortje, kort")
        dayProps["kcal"] = field("number", "Totaal kcal van de dag (schatting)")
        dayProps["protein_g"] = field("number", "Totaal gram eiwit van de dag (schatting)")
        dayProps["how_to"] = field("string", "Hoe maak je het avondeten: 1 à 2 korte zinnen")
        let day: [String: Any] = [
            "type": "object",
            "additionalProperties": false,
            "required": ["day", "breakfast", "lunch", "dinner", "snack", "kcal", "protein_g", "how_to"],
            "properties": dayProps,
        ]
        var days = field("array", "Weekmenu: precies 7 dagen, maandag tot en met zondag, met de producten van de lijst (olie, zout, peper en kruiden mag je veronderstellen)")
        days["items"] = day

        var props: [String: Any] = [:]
        props["week_label"] = field("string", "Bv. 'Week van 8 december'")
        props["total_eur"] = field("number", "Totaalprijs in euro")
        props["items"] = itemsArray
        props["days"] = days
        props["tips"] = field("string", "1–2 zinnen met de beste deals of bespaartips")

        let schema: [String: Any] = [
            "type": "object",
            "additionalProperties": false,
            "required": ["week_label", "total_eur", "items", "days", "tips"],
            "properties": props,
        ]
        return [
            "name": "save_shopping_plan",
            "description": "Sla de definitieve boodschappenlijst voor deze week op. Roep dit precies één keer aan, als laatste stap.",
            "strict": true,
            "input_schema": schema,
        ]
    }

    private static func prompt(_ s: SmartListSettings, profile: Profile, theme: String, recent: [String], dinners: [String]) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "nl_BE")
        f.dateFormat = "EEEE d MMMM yyyy"
        let place = s.city.trimmingCharacters(in: .whitespaces).isEmpty ? (s.country == "NL" ? "Nederland" : "België") : "\(s.city), \(s.country == "NL" ? "Nederland" : "België")"
        let target = max(10, s.budget - 5)
        let gym = profile.gymDays.sorted { ($0 + 6) % 7 < ($1 + 6) % 7 }.compactMap { weekdayNames.indices.contains($0) ? weekdayNames[$0].lowercased() : nil }
        let training = gym.isEmpty ? "4× per week" : "trainingsdagen: \(gym.joined(separator: ", "))"
        var lines = [
            "Vandaag is het \(f.string(from: Date())). Ik woon in \(place) en doe aan krachttraining (\(training)).",
            "Maak mijn boodschappenlijst voor de komende 7 dagen, voor 1 persoon, plus een weekmenu per dag (maandag t/m zondag): ontbijt, lunch, avondeten en een tussendoortje.",
            "",
            "Zoek eerst de folders/promoties van DEZE week bij: \(s.stores.joined(separator: ", ")). Bouw de lijst zoveel mogelijk rond die acties.",
            "Budget: absoluut maximum €\(Fmt.num(s.budget)), mik op €\(Fmt.num(target)) of minder. Het totaal mag het maximum nooit overschrijden.",
            "Voeding per dag: ± \(Fmt.num(profile.targets.kcal)) kcal en minstens \(Fmt.num(profile.targets.p)) g eiwit. Goedkope eiwitbronnen zijn welkom.",
            "Thema van de week: \(theme) – laat een paar avondmaaltijden in die keuken vallen.",
            "Weekmenu: gebruik alleen wat op de lijst staat. Restjes hergebruiken mag (bv. 2 avonden hetzelfde) om binnen budget te blijven.\(gym.isEmpty ? "" : " Geef op trainingsdagen iets meer koolhydraten rond de training.")",
        ]
        if s.exam {
            lines.append("Het is blok-/examenweek: alles moet snel en makkelijk zijn (max. 10 minuten bereiding), denk aan meal prep, diepvries en kant-en-klare basisproducten.")
        }
        if !recent.isEmpty {
            lines.append("Zorg voor variatie: deze hoofdproducten had ik de afgelopen weken al, kies waar het kan iets anders: \(recent.joined(separator: ", ")).")
        }
        if !dinners.isEmpty {
            lines.append("Deze avondmaaltijden had ik recent al, herhaal ze niet: \(dinners.joined(separator: "; ")).")
        }
        let wishes = s.wishes.trimmingCharacters(in: .whitespacesAndNewlines)
        if !wishes.isEmpty { lines.append("Mijn wensen: \(wishes)") }
        lines.append("")
        lines.append("Gebruik realistische Belgische/Nederlandse winkelprijzen. Sla het resultaat op met save_shopping_plan.")
        return lines.joined(separator: "\n")
    }

    /// Maakt de weeklijst. Kan 1–3 minuten duren (Claude zoekt eerst de folders).
    static func makePlan(settings s: SmartListSettings, profile: Profile, apiKey: String) async throws -> SmartPlan {
        guard !apiKey.isEmpty else { throw ClaudeError.noKey }
        let theme = s.theme == "Verras me" ? (SmartListSettings.themes.dropFirst().randomElement() ?? "Italiaans") : s.theme
        let history = SmartPlanHistory.load().prefix(3)
        let recent = Array(Set(history.flatMap { plan in
            plan.items.filter { $0.category == "Vlees, vis & eiwit" || $0.category == "Groente & fruit" }.map { $0.name }
        })).sorted().prefix(25)
        let dinners = Array(Set(history.prefix(2).flatMap { $0.days.map { $0.dinner } }.filter { !$0.isEmpty })).sorted().prefix(14)

        var search: [String: Any] = [
            "type": "web_search_20260318",
            "name": "web_search",
            "max_uses": 6,
        ]
        var location: [String: Any] = [
            "type": "approximate",
            "country": s.country,
            "timezone": s.country == "NL" ? "Europe/Amsterdam" : "Europe/Brussels",
        ]
        let city = s.city.trimmingCharacters(in: .whitespaces)
        if !city.isEmpty { location["city"] = city }
        search["user_location"] = location

        var messages: [[String: Any]] = [
            ["role": "user", "content": prompt(s, profile: profile, theme: theme, recent: Array(recent), dinners: Array(dinners))],
        ]
        let useFallbacks = s.model != "claude-haiku-5-5" // Haiku heeft geen server-side fallback
        var container: String? = nil
        var searches = 0

        for attempt in 0..<6 {
            var body: [String: Any] = [
                "model": s.model,
                "max_tokens": 16000,
                "output_config": ["effort": "medium"],
                "system": "Je bent een slimme, budgetbewuste boodschappenplanner voor een student die aan krachttraining doet. Je baseert je op de actuele folders van deze week, houdt het budget strikt aan en zorgt elke week voor variatie.",
                "tools": [search, planTool],
                "tool_choice": ["type": "auto"],
                "messages": messages,
            ]
            if useFallbacks { body["fallbacks"] = "default" }
            if let container = container { body["container"] = container }

            var request = URLRequest(url: endpoint)
            request.httpMethod = "POST"
            request.timeoutInterval = 300
            request.setValue("application/json", forHTTPHeaderField: "content-type")
            request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
            request.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
            if useFallbacks { request.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta") }
            request.httpBody = try JSONSerialization.data(withJSONObject: body)

            let (data, response) = try await URLSession.shared.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
            guard status == 200 else {
                let message = ((json["error"] as? [String: Any])?["message"] as? String) ?? String(data: data, encoding: .utf8) ?? ""
                throw ClaudeError.http(status, message)
            }

            let content = json["content"] as? [[String: Any]] ?? []
            let stop = json["stop_reason"] as? String ?? ""
            if let usage = json["usage"] as? [String: Any], let server = usage["server_tool_use"] as? [String: Any] {
                searches += (server["web_search_requests"] as? Int) ?? 0
            }
            if let c = json["container"] as? [String: Any], let id = c["id"] as? String { container = id }

            if stop == "refusal" { throw ClaudeError.refusal }
            if stop == "max_tokens" { throw ClaudeError.truncated }

            if let call = content.first(where: { ($0["type"] as? String) == "tool_use" && ($0["name"] as? String) == "save_shopping_plan" }),
               let input = call["input"] as? [String: Any] {
                return parse(input, theme: theme, model: (json["model"] as? String) ?? s.model, searches: searches)
            }

            // Antwoord ongewijzigd terugsturen en verder laten gaan.
            messages.append(["role": "assistant", "content": content])
            if stop == "pause_turn" { continue } // server-side zoeken nog bezig
            if attempt < 5 {
                messages.append(["role": "user", "content": "Sla de lijst nu op met save_shopping_plan."])
            }
        }
        throw ClaudeError.noPlan
    }

    private static func number(_ v: Any?) -> Double {
        if let d = v as? Double { return d }
        if let i = v as? Int { return Double(i) }
        if let s = v as? String { return Double(s.replacingOccurrences(of: ",", with: ".")) ?? 0 }
        return 0
    }

    private static func parse(_ input: [String: Any], theme: String, model: String, searches: Int) -> SmartPlan {
        let rawItems = input["items"] as? [[String: Any]] ?? []
        let items = rawItems.map { i in
            SmartItem(
                name: i["name"] as? String ?? "?",
                amount: i["amount"] as? String ?? "",
                store: i["store"] as? String ?? "",
                priceEur: number(i["price_eur"]),
                promo: i["promo"] as? String ?? "",
                category: (i["category"] as? String).flatMap { categories.contains($0) ? $0 : nil } ?? "Overig"
            )
        }
        let rawDays = input["days"] as? [[String: Any]] ?? []
        let days = rawDays.map { d in
            SmartDay(
                day: d["day"] as? String ?? "",
                breakfast: d["breakfast"] as? String ?? "",
                lunch: d["lunch"] as? String ?? "",
                dinner: d["dinner"] as? String ?? "",
                snack: d["snack"] as? String ?? "",
                kcal: number(d["kcal"]),
                proteinG: number(d["protein_g"]),
                howTo: d["how_to"] as? String ?? ""
            )
        }
        let total = items.reduce(0) { $0 + $1.priceEur }
        return SmartPlan(
            weekLabel: input["week_label"] as? String ?? "Deze week",
            theme: theme,
            totalEur: total > 0 ? total : number(input["total_eur"]),
            items: items,
            days: days,
            tips: input["tips"] as? String ?? "",
            model: model,
            searches: searches
        )
    }
}

// MARK: Scherm

struct SmartShoppingView: View {
    @EnvironmentObject var store: Store
    @State private var settings = SmartListSettings.load()
    @State private var keyInput = ""
    @State private var hasKey = KeychainStore.read() != nil
    @State private var plan: SmartPlan? = SmartPlanHistory.load().first
    @State private var busy = false
    @State private var errorText: String? = nil
    @State private var added = false

    var body: some View {
        Form {
            if let plan = plan, !busy {
                planSection(plan)
            }
            generateSection
            if let errorText = errorText {
                Section { Text(errorText).foregroundStyle(Theme.red) }
                    .listRowBackground(Theme.card)
            }
            budgetSection
            weekSection
            claudeSection
        }
        .scrollContentBackground(.hidden)
        .background(Theme.bg)
        .navigationTitle("Slimme weeklijst")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: settings) { _, newValue in newValue.save() }
    }

    private var costHint: String {
        SmartListSettings.models.first { $0.id == settings.model }?.cost ?? ""
    }

    private var generateSection: some View {
        Section {
            Button {
                Task { await generate() }
            } label: {
                HStack {
                    if busy { ProgressView().tint(.white) }
                    Text(busy ? "Claude bekijkt de folders…" : (plan == nil ? "Maak mijn weeklijst" : "Nieuwe weeklijst maken"))
                }
            }
            .buttonStyle(.primary)
            .disabled(busy || !hasKey || settings.stores.isEmpty)
        } footer: {
            Text(busy
                 ? "Dit duurt meestal 1 à 2 minuten: Claude zoekt de acties van deze week en rekent je budget uit."
                 : (hasKey ? "\(costHint) · betaald met je eigen Claude API-tegoed." : "Vul onderaan eerst je Claude API-sleutel in."))
        }
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets())
    }

    private var budgetSection: some View {
        Section("Budget & winkels") {
            Stepper("Max. budget: €\(Fmt.num(settings.budget))", value: $settings.budget, in: 20...150, step: 5)
            ForEach(SmartListSettings.allStores, id: \.self) { shop in
                Toggle(shop, isOn: storeBinding(shop))
            }
        }
        .listRowBackground(Theme.card)
    }

    private func storeBinding(_ shop: String) -> Binding<Bool> {
        Binding(
            get: { settings.stores.contains(shop) },
            set: { on in
                if on { settings.stores.append(shop) } else { settings.stores.removeAll { $0 == shop } }
            }
        )
    }

    private var weekSection: some View {
        Section("Deze week") {
            Picker("Thema", selection: $settings.theme) {
                ForEach(SmartListSettings.themes, id: \.self) { Text($0).tag($0) }
            }
            Toggle("Blok-/examenweek (snel & makkelijk)", isOn: $settings.exam)
            TextField("Wensen, bv. geen vis, lactosevrij…", text: $settings.wishes, axis: .vertical)
        }
        .listRowBackground(Theme.card)
    }

    private var claudeSection: some View {
        Section {
            Picker("Land", selection: $settings.country) {
                Text("België").tag("BE")
                Text("Nederland").tag("NL")
            }
            TextField("Stad (optioneel, voor lokale folders)", text: $settings.city)
            Picker("Model", selection: $settings.model) {
                ForEach(SmartListSettings.models) { Text($0.name).tag($0.id) }
            }
            keyRow
        } header: {
            Text("Claude")
        } footer: {
            Text("Maak een sleutel aan op platform.claude.com (API keys) en zet er wat tegoed op bij Billing (minimum $5). Je sleutel blijft in de sleutelhanger van je iPhone en gaat alleen naar Anthropic.")
        }
        .listRowBackground(Theme.card)
    }

    @ViewBuilder
    private var keyRow: some View {
        if hasKey {
            HStack {
                Label("API-sleutel opgeslagen", systemImage: "checkmark.seal.fill")
                Spacer()
                Button("Wis", role: .destructive) {
                    KeychainStore.delete()
                    hasKey = false
                }
                .buttonStyle(.borderless)
            }
        } else {
            SecureField("Claude API-sleutel (sk-ant-…)", text: $keyInput)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Sleutel bewaren") {
                KeychainStore.save(keyInput.trimmingCharacters(in: .whitespacesAndNewlines))
                keyInput = ""
                hasKey = KeychainStore.read() != nil
            }
            .disabled(keyInput.trimmingCharacters(in: .whitespaces).count < 20)
        }
    }

    @ViewBuilder
    private func planSection(_ plan: SmartPlan) -> some View {
        let over = plan.totalEur > settings.budget
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Text(plan.weekLabel).font(.headline)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("€\(Fmt.num(plan.totalEur, 2))").font(.title.weight(.bold)).monospacedDigit()
                    Text("van max. €\(Fmt.num(settings.budget))").foregroundStyle(over ? Theme.red : Theme.text2)
                }
                Text("Thema: \(plan.theme) · \(plan.items.count) producten · \(plan.searches) zoekopdrachten")
                    .font(.caption)
                    .foregroundStyle(Theme.text2)
                if !plan.tips.isEmpty {
                    Text(plan.tips).font(.subheadline).foregroundStyle(Theme.text2).padding(.top, 2)
                }
            }
            .padding(.vertical, 4)
            Button(added ? "Op je boodschappenlijst gezet" : "Zet alles op mijn boodschappenlijst") {
                for item in plan.items {
                    let detail = ([item.amount, "€\(Fmt.num(item.priceEur, 2))", item.store] + (item.promo.isEmpty ? [] : [item.promo]))
                        .filter { !$0.isEmpty }
                        .joined(separator: " · ")
                    store.addShopping(item.name, amount: detail, category: item.category)
                }
                added = true
            }
            .disabled(added)
        }
        .listRowBackground(Theme.card)

        if !plan.days.isEmpty {
            Section("Weekmenu") {
                ForEach(plan.days) { d in dayRow(d) }
            }
            .listRowBackground(Theme.card)
        }

        ForEach(Shopping.categories, id: \.self) { cat in
            let items = plan.items.filter { $0.category == cat }
            if !items.isEmpty {
                Section(cat) {
                    ForEach(items) { item in
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name)
                                Text([item.amount, item.store].filter { !$0.isEmpty }.joined(separator: " · "))
                                    .font(.caption)
                                    .foregroundStyle(Theme.text2)
                                if !item.promo.isEmpty {
                                    Label(item.promo, systemImage: "tag.fill")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(Theme.red)
                                }
                            }
                            Spacer()
                            Text("€\(Fmt.num(item.priceEur, 2))").monospacedDigit()
                        }
                    }
                }
                .listRowBackground(Theme.card)
            }
        }
    }

    private var todayName: String {
        ClaudeShopping.weekdayNames[Calendar.current.component(.weekday, from: Date()) - 1]
    }

    private var gymDayNames: Set<String> {
        Set(store.data.profile.gymDays.compactMap { ClaudeShopping.weekdayNames.indices.contains($0) ? ClaudeShopping.weekdayNames[$0] : nil })
    }

    private func dayRow(_ d: SmartDay) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(d.day).font(.headline)
                if d.day == todayName {
                    Text("VANDAAG")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Theme.red, in: Capsule())
                }
                if gymDayNames.contains(d.day) {
                    Image(systemName: "dumbbell.fill").font(.caption).foregroundStyle(Theme.red)
                }
                Spacer()
                Text("\(Fmt.num(d.kcal)) kcal · \(Fmt.num(d.proteinG)) g eiwit")
                    .font(.caption)
                    .foregroundStyle(Theme.text2)
                    .monospacedDigit()
            }
            mealLine("sunrise.fill", d.breakfast)
            mealLine("sun.max.fill", d.lunch)
            mealLine("moon.stars.fill", d.dinner)
            mealLine("carrot.fill", d.snack)
            if !d.howTo.isEmpty {
                Text(d.howTo).font(.caption).foregroundStyle(Theme.text2)
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private func mealLine(_ icon: String, _ text: String) -> some View {
        if !text.isEmpty {
            Label {
                Text(text).font(.subheadline)
            } icon: {
                Image(systemName: icon).font(.caption).foregroundStyle(Theme.text2)
            }
        }
    }

    private func generate() async {
        guard let key = KeychainStore.read() else {
            errorText = ClaudeError.noKey.errorDescription
            return
        }
        busy = true
        errorText = nil
        added = false
        do {
            let result = try await ClaudeShopping.makePlan(settings: settings, profile: store.data.profile, apiKey: key)
            SmartPlanHistory.add(result)
            plan = result
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
        busy = false
    }
}
