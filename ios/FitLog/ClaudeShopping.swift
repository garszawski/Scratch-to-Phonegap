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

/// Eén eetmoment uit de weekplanning.
struct SmartMeal: Codable, Hashable {
    var slot: String // Meal.rawValue: ontbijt, lunch, diner, snack
    var time: String // HH:mm
    var name: String
    var note: String
    var howTo: String
    var kcal: Double
    var p: Double
    var c: Double
    var f: Double
}

/// Eén dag uit de weekplanning.
struct SmartDay: Codable, Identifiable, Hashable {
    var id = UUID().uuidString
    var date: String // yyyy-MM-dd
    var prep: String
    var meals: [SmartMeal]

    var kcal: Double { meals.reduce(0) { $0 + $1.kcal } }
    var protein: Double { meals.reduce(0) { $0 + $1.p } }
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

    /// Zet het weekmenu om naar geplande maaltijden voor de app.
    var plannedMeals: [PlannedMeal] {
        days.filter { !$0.date.isEmpty }.flatMap { d in
            d.meals.map { m in
                PlannedMeal(date: d.date, time: m.time, meal: m.slot, name: m.name, note: m.note, howTo: m.howTo,
                            kcal: m.kcal, p: m.p, c: m.c, f: m.f)
            }
        }
    }

    var prepNotes: [PrepNote] {
        days.filter { !$0.date.isEmpty && !$0.prep.isEmpty }.map { PrepNote(date: $0.date, text: $0.prep) }
    }
}

// Vergevingsgezind: lijsten van een oudere app-versie blijven leesbaar.
extension SmartDay {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(id: c.value(.id, UUID().uuidString), date: c.value(.date, ""), prep: c.value(.prep, ""), meals: c.list(.meals))
    }
}

extension SmartPlan {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: c.value(.id, UUID().uuidString),
            created: c.value(.created, Date()),
            weekLabel: c.value(.weekLabel, "Weeklijst"),
            theme: c.value(.theme, ""),
            totalEur: c.value(.totalEur, 0),
            items: c.list(.items),
            days: c.list(.days),
            tips: c.value(.tips, ""),
            model: c.value(.model, ""),
            searches: c.int(.searches, 0)
        )
    }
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

    private static func planTool(dates: [String]) -> [String: Any] {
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
        var mealProps: [String: Any] = [:]
        let slotEnum: [String: Any] = [
            "type": "string",
            "enum": ["ontbijt", "lunch", "diner", "snack"],
            "description": "Soort eetmoment; snack = tussendoor, ook voor of na de training",
        ]
        mealProps["slot"] = slotEnum
        mealProps["time"] = field("string", "Tijdstip in 24-uursnotatie HH:MM, bv. '07:30'")
        mealProps["name"] = field("string", "Wat je eet, concreet met hoeveelheden, bv. '250 g skyr + 40 g havermout + 1 banaan'")
        mealProps["note"] = field("string", "Korte context zoals 'voor de training', 'na de training' of 'restje van gisteren'; anders lege string")
        mealProps["how_to"] = field("string", "Bereiding in 1 zin; lege string als er niets te bereiden valt")
        mealProps["kcal"] = field("number", "kcal van dit eetmoment")
        mealProps["protein_g"] = field("number", "Gram eiwit")
        mealProps["carbs_g"] = field("number", "Gram koolhydraten")
        mealProps["fat_g"] = field("number", "Gram vet")
        let meal: [String: Any] = [
            "type": "object",
            "additionalProperties": false,
            "required": ["slot", "time", "name", "note", "how_to", "kcal", "protein_g", "carbs_g", "fat_g"],
            "properties": mealProps,
        ]

        var dayProps: [String: Any] = [:]
        let dateEnum: [String: Any] = ["type": "string", "enum": dates, "description": "Datum (yyyy-MM-dd)"]
        dayProps["date"] = dateEnum
        dayProps["prep"] = field("string", "Meal prep voor deze dag, bv. 'Kook 500 g rijst en bak 900 g kip voor ma t/m wo'; lege string als er niets te preppen is")
        let mealsArray: [String: Any] = ["type": "array", "items": meal, "description": "4 à 6 eetmomenten, in volgorde van tijd"]
        dayProps["meals"] = mealsArray
        let day: [String: Any] = [
            "type": "object",
            "additionalProperties": false,
            "required": ["date", "prep", "meals"],
            "properties": dayProps,
        ]
        var days = field("array", "Weekplanning: precies 7 dagen, één per datum, met alleen producten van de lijst (olie, zout, peper en kruiden mag je veronderstellen)")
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

    private static func prompt(_ s: SmartListSettings, profile: Profile, theme: String, dates: [String],
                               recent: [String], dinners: [String]) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "nl_BE")
        f.dateFormat = "EEEE d MMMM yyyy"
        let place = s.city.trimmingCharacters(in: .whitespaces).isEmpty ? (s.country == "NL" ? "Nederland" : "België") : "\(s.city), \(s.country == "NL" ? "Nederland" : "België")"
        let target = max(10, s.budget - 5)
        let gym = profile.gymDays.sorted { ($0 + 6) % 7 < ($1 + 6) % 7 }.compactMap { weekdayNames.indices.contains($0) ? weekdayNames[$0].lowercased() : nil }
        let gymTime = String(format: "%02d:%02d", profile.gymHour, profile.gymMinute)
        let training = gym.isEmpty
            ? "Ik doe 4× per week krachttraining, meestal rond \(gymTime)."
            : "Ik doe krachttraining op \(gym.joined(separator: ", ")), telkens rond \(gymTime) (± 1,5 uur)."
        let first = dates.first.map { f.string(from: Day.date($0)) } ?? ""
        let last = dates.last.map { f.string(from: Day.date($0)) } ?? ""
        let t = profile.targets
        var lines = [
            "Vandaag is het \(f.string(from: Date())). Ik woon in \(place). \(training)",
            "Maak mijn boodschappenlijst en een weekplanning (wanneer ik wat eet) voor 1 persoon, van \(first) t/m \(last).",
            "",
            "BOODSCHAPPEN",
            "- Zoek eerst de folders/promoties van DEZE week bij: \(s.stores.joined(separator: ", ")). Bouw alles zoveel mogelijk rond die acties.",
            "- Budget: absoluut maximum €\(Fmt.num(s.budget)), mik op €\(Fmt.num(target)) of minder. Het totaal mag het maximum nooit overschrijden.",
            "- De hoeveelheden moeten precies genoeg zijn voor de weekplanning: niet te veel, niet te weinig.",
            "",
            "WEEKPLANNING (zo optimaal mogelijk voor spieropbouw)",
            "- Dagdoel: ± \(Fmt.num(t.kcal)) kcal, minstens \(Fmt.num(t.p)) g eiwit, ± \(Fmt.num(t.c)) g koolhydraten en ± \(Fmt.num(t.f)) g vet. Elke dag binnen ±10 %.",
            "- 4 à 6 eetmomenten per dag met een vast tijdstip. Verdeel het eiwit: 25–45 g per hoofdmaaltijd, geen dag met bijna al het eiwit in één maaltijd.",
            "- Trainingsdagen: 1,5 à 2,5 uur vóór de training een maaltijd of snack met vooral koolhydraten, wat eiwit en weinig vet; binnen 1 à 2 uur na de training een maaltijd met 30–45 g eiwit en flink wat koolhydraten. Zet dat in note.",
            "- Rustdagen: iets minder koolhydraten, evenveel eiwit.",
            "- Een eiwitrijk moment voor het slapengaan (bv. kwark of skyr) is welkom.",
            "- Meal prep: kook in 1 à 2 sessies per week voor meerdere dagen en zet dat in prep van die dag. Restjes hergebruiken mag.",
            "- Realistische tijden voor een student: ontbijt rond 7:30–8:30, lunch rond 12:30, avondeten rond 18:30–19:30, tenzij de training iets anders vraagt.",
            "- Thema van de week: \(theme) – laat een paar avondmaaltijden in die keuken vallen.",
        ]
        if s.exam {
            lines.append("- Het is blok-/examenweek: alles moet snel en makkelijk zijn (max. 10 minuten bereiding), denk aan meal prep, diepvries en kant-en-klare basisproducten. Hou de eetmomenten regelmatig, dat helpt ook bij het studeren.")
        }
        if !recent.isEmpty {
            lines.append("- Variatie: deze hoofdproducten had ik de afgelopen weken al, kies waar het kan iets anders: \(recent.joined(separator: ", ")).")
        }
        if !dinners.isEmpty {
            lines.append("- Deze avondmaaltijden had ik recent al, herhaal ze niet: \(dinners.joined(separator: "; ")).")
        }
        let wishes = s.wishes.trimmingCharacters(in: .whitespacesAndNewlines)
        if !wishes.isEmpty { lines.append("- Mijn wensen (gaan voor): \(wishes)") }
        lines.append("")
        lines.append("Gebruik realistische Belgische/Nederlandse winkelprijzen en voedingswaarden. Sla het resultaat op met save_shopping_plan.")
        return lines.joined(separator: "\n")
    }

    /// Maakt de weeklijst. Kan 1–3 minuten duren (Claude zoekt eerst de folders).
    static func makePlan(settings s: SmartListSettings, profile: Profile, start: Date, apiKey: String) async throws -> SmartPlan {
        guard !apiKey.isEmpty else { throw ClaudeError.noKey }
        let firstDay = Day.key(from: start)
        let dates = (0..<7).map { Day.add(firstDay, days: $0) }
        let theme = s.theme == "Verras me" ? (SmartListSettings.themes.dropFirst().randomElement() ?? "Italiaans") : s.theme
        let history = SmartPlanHistory.load().prefix(3)
        let recent = Array(Set(history.flatMap { plan in
            plan.items.filter { $0.category == "Vlees, vis & eiwit" || $0.category == "Groente & fruit" }.map { $0.name }
        })).sorted().prefix(25)
        let dinners = Array(Set(history.prefix(2).flatMap { plan in
            plan.days.flatMap { d in d.meals.filter { $0.slot == "diner" }.map { $0.name } }
        })).sorted().prefix(14)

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
            ["role": "user", "content": prompt(s, profile: profile, theme: theme, dates: dates, recent: Array(recent), dinners: Array(dinners))],
        ]
        let useFallbacks = s.model != "claude-haiku-5-5" // Haiku heeft geen server-side fallback
        var container: String? = nil
        var searches = 0

        for attempt in 0..<6 {
            var body: [String: Any] = [
                "model": s.model,
                "max_tokens": 16000,
                "output_config": ["effort": "medium"],
                "system": "Je bent een slimme, budgetbewuste boodschappen- en voedingsplanner voor een student die aan krachttraining doet. Je baseert je op de actuele folders van deze week, houdt het budget strikt aan, plant de maaltijden rond de trainingen en zorgt elke week voor variatie.",
                "tools": [search, planTool(dates: dates)],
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
        let slots = Set(Meal.allCases.map { $0.rawValue })
        let days = rawDays.map { d -> SmartDay in
            let rawMeals = d["meals"] as? [[String: Any]] ?? []
            let meals = rawMeals.map { m in
                SmartMeal(
                    slot: (m["slot"] as? String).flatMap { slots.contains($0) ? $0 : nil } ?? "snack",
                    time: MealTime.normalize(m["time"] as? String ?? "12:00"),
                    name: m["name"] as? String ?? "Maaltijd",
                    note: m["note"] as? String ?? "",
                    howTo: m["how_to"] as? String ?? "",
                    kcal: number(m["kcal"]),
                    p: number(m["protein_g"]),
                    c: number(m["carbs_g"]),
                    f: number(m["fat_g"])
                )
            }.sorted { $0.time < $1.time }
            return SmartDay(date: d["date"] as? String ?? "", prep: d["prep"] as? String ?? "", meals: meals)
        }.sorted { $0.date < $1.date }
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
    @State private var applied = false
    @State private var startDate = SmartShoppingView.defaultStart()

    /// Za/zo → planning vanaf volgende maandag, anders vanaf vandaag.
    static func defaultStart() -> Date {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        switch cal.component(.weekday, from: today) {
        case 7: return cal.date(byAdding: .day, value: 2, to: today) ?? today
        case 1: return cal.date(byAdding: .day, value: 1, to: today) ?? today
        default: return today
        }
    }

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
            DatePicker("Planning vanaf", selection: $startDate, in: Calendar.current.startOfDay(for: Date())..., displayedComponents: .date)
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
            Button {
                apply(plan)
            } label: {
                Label(applied ? "Staat op je lijst en in je weekplanning" : "Zet in de app: boodschappen + weekplanning",
                      systemImage: applied ? "checkmark.circle.fill" : "square.and.arrow.down.fill")
            }
            .disabled(applied)
            if applied {
                NavigationLink { MealPlanView() } label: {
                    Label("Bekijk je weekplanning", systemImage: "calendar")
                }
            }
        }
        .listRowBackground(Theme.card)

        if !plan.days.isEmpty {
            Section("Weekplanning") {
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

    private func isGymDay(_ date: String) -> Bool {
        store.data.profile.gymDays.contains(Calendar.current.component(.weekday, from: Day.date(date)) - 1)
    }

    private func dayRow(_ d: SmartDay) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(Day.long(d.date).capitalized).font(.headline)
                if isGymDay(d.date) {
                    Image(systemName: "dumbbell.fill").font(.caption).foregroundStyle(Theme.red)
                }
                Spacer()
                Text("\(Fmt.num(d.kcal)) kcal · \(Fmt.num(d.protein)) g eiwit")
                    .font(.caption)
                    .foregroundStyle(Theme.text2)
                    .monospacedDigit()
            }
            if !d.prep.isEmpty {
                Label(d.prep, systemImage: "fork.knife")
                    .font(.caption)
                    .foregroundStyle(Theme.text2)
            }
            ForEach(d.meals, id: \.self) { m in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(m.time)
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(m.note.isEmpty ? Theme.text2 : Theme.red)
                        .frame(width: 40, alignment: .leading)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(m.name).font(.subheadline)
                        Text(mealMeta(m))
                            .font(.caption2)
                            .foregroundStyle(Theme.text2)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func mealMeta(_ m: SmartMeal) -> String {
        var parts: [String] = [Meal(rawValue: m.slot)?.label ?? "Eten"]
        if !m.note.isEmpty { parts.append(m.note) }
        parts.append("\(Fmt.num(m.kcal)) kcal · \(Fmt.num(m.p)) g eiwit")
        return parts.joined(separator: " · ")
    }

    private func apply(_ plan: SmartPlan) {
        for item in plan.items {
            let detail = ([item.amount, "€\(Fmt.num(item.priceEur, 2))", item.store] + (item.promo.isEmpty ? [] : [item.promo]))
                .filter { !$0.isEmpty }
                .joined(separator: " · ")
            store.addShopping(item.name, amount: detail, category: item.category)
        }
        store.applyMealPlan(plan.plannedMeals, prep: plan.prepNotes)
        applied = true
    }

    private func generate() async {
        guard let key = KeychainStore.read() else {
            errorText = ClaudeError.noKey.errorDescription
            return
        }
        busy = true
        errorText = nil
        applied = false
        do {
            let result = try await ClaudeShopping.makePlan(settings: settings, profile: store.data.profile, start: startDate, apiKey: key)
            SmartPlanHistory.add(result)
            plan = result
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
        busy = false
    }
}
