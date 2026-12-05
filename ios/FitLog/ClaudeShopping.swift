import SwiftUI
import UIKit
import Security
import UserNotifications

// MARK: - Slimme weeklijst met Claude
//
// Claude zoekt de folders/promoties van deze week bij jouw supermarkten en maakt in één keer je
// boodschappenlijst + weekplanning (wanneer eet je wat). Rechtstreeks naar de Claude API met je eigen
// API-sleutel (raw HTTP: Swift heeft geen officiële Anthropic SDK). De sleutel staat in de iOS-sleutelhanger.
//
// Snel en zuinig:
// - standaard Claude Haiku 5.5 met weinig "denkwerk" (effort low);
// - gewone web search (zonder dynamische filtering, die laat Claude eerst code schrijven: trager), max. 4 zoekopdrachten;
// - de gevonden folderacties worden per week onthouden: een nieuwe lijst in dezelfde week zoekt niet opnieuw;
// - de aanvraag loopt via een achtergrond-URLSession: je mag de app verlaten, je krijgt een melding als het klaar is,
//   en het resultaat staat meteen in je weekplanning en op je boodschappenlijst.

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

// MARK: Instellingen

struct ClaudeModelOption: Identifiable, Hashable {
    let id: String
    let name: String
    let cost: String
}

struct SmartListSettings: Codable, Equatable {
    var version = 2
    var model = "claude-haiku-5-5"
    var budget: Double = 50
    var stores: [String] = ["Aldi", "Lidl", "Colruyt", "Delhaize"]
    var city = ""
    var country = "BE"
    var theme = "Verras me"
    var exam = false
    var wishes = ""

    static let models = [
        ClaudeModelOption(id: "claude-haiku-5-5", name: "Claude Haiku 5.5 (snelst, goedkoopst)",
                          cost: "± €0,05 met folders zoeken, ± €0,01 als de folders al bekend zijn"),
        ClaudeModelOption(id: "claude-sonnet-5-5", name: "Claude Sonnet 5.5", cost: "± €0,30 per weekmenu"),
        ClaudeModelOption(id: "claude-opus-5-5", name: "Claude Opus 5.5 (traag, duur)", cost: "± €0,50 per weekmenu"),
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

extension SmartListSettings {
    init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // Versie 1 had Opus als standaard (traag en duur): eenmalig terug naar Haiku.
        if c.int(.version, 1) >= 2 { model = c.value(.model, model) }
        budget = c.value(.budget, budget)
        stores = c.value(.stores, stores)
        city = c.value(.city, city)
        country = c.value(.country, country)
        theme = c.value(.theme, theme)
        exam = c.value(.exam, exam)
        wishes = c.value(.wishes, wishes)
    }
}

// MARK: Resultaat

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
    var costUsd: Double = 0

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

    var lastDate: String { days.map { $0.date }.max() ?? "" }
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
            searches: c.int(.searches, 0),
            costUsd: c.value(.costUsd, 0)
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

// MARK: Folderacties van deze week (onthouden)

struct SmartPromo: Codable, Hashable {
    var store: String
    var product: String
    var priceEur: Double
    var promo: String
}

struct PromoCache: Codable {
    var week: String
    var country: String
    var stores: [String]
    var promos: [SmartPromo]

    static func weekKey(_ date: Date = Date()) -> String {
        var cal = Calendar(identifier: .iso8601)
        cal.timeZone = .current
        let c = cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return "\(c.yearForWeekOfYear ?? 0)-W\(c.weekOfYear ?? 0)"
    }

    static func load() -> PromoCache? {
        guard let raw = UserDefaults.standard.data(forKey: "smartPromos") else { return nil }
        return try? JSONDecoder().decode(PromoCache.self, from: raw)
    }

    static func save(_ cache: PromoCache) {
        if let raw = try? JSONEncoder().encode(cache) { UserDefaults.standard.set(raw, forKey: "smartPromos") }
    }

    /// De acties van deze week voor deze winkels, als Claude ze deze week al opzocht.
    static func valid(for s: SmartListSettings) -> [SmartPromo]? {
        guard let c = load(), c.week == weekKey(), c.country == s.country,
              Set(s.stores).isSubset(of: Set(c.stores)) else { return nil }
        let wanted = s.stores.map { $0.lowercased() }
        let promos = c.promos.filter { p in wanted.contains { p.store.lowercased().contains($0) } }
        return promos.isEmpty ? nil : promos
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
        case .noPlan: return "Claude gaf geen weekmenu terug. Probeer het opnieuw."
        case .truncated: return "Het antwoord werd te lang. Probeer het opnieuw."
        }
    }
}

struct ClaudeRequest {
    let body: [String: Any]
    let dates: [String]
    let theme: String
}

enum ClaudeShopping {
    static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    static let categories = Shopping.categories
    /// Index = Calendar-weekdag − 1 (0 = zondag), zoals profile.gymDays.
    static let weekdayNames = ["Zondag", "Maandag", "Dinsdag", "Woensdag", "Donderdag", "Vrijdag", "Zaterdag"]

    /// Opus en Sonnet krijgen bij een weigering automatisch een ander model; Haiku ondersteunt dat niet.
    static func usesFallbacks(_ model: String) -> Bool { !model.contains("haiku") }

    // MARK: Prijzen (USD per miljoen tokens) en kosten

    private static func price(_ model: String, inputTokens: Double) -> (input: Double, output: Double) {
        if model.contains("opus") { return (4, 20) }
        if model.contains("sonnet") { return (2, 10) }
        return inputTokens > 100_000 ? (0.5, 2.5) : (0.10, 0.50)
    }

    static func searchCount(_ usage: [String: Any]) -> Int {
        Int(number((usage["server_tool_use"] as? [String: Any])?["web_search_requests"]))
    }

    static func cost(model: String, usage: [String: Any]) -> Double {
        let input = number(usage["input_tokens"])
        let cacheWrite = number(usage["cache_creation_input_tokens"])
        let cacheRead = number(usage["cache_read_input_tokens"])
        let output = number(usage["output_tokens"])
        let p = price(model, inputTokens: input + cacheWrite + cacheRead)
        let tokens = (input + cacheWrite * 1.25 + cacheRead * 0.1) * p.input + output * p.output
        return tokens / 1_000_000 + Double(searchCount(usage)) * 0.01
    }

    // MARK: Tools

    private static func field(_ type: String, _ description: String) -> [String: Any] {
        ["type": type, "description": description]
    }

    private static func searchTool(_ s: SmartListSettings) -> [String: Any] {
        var location: [String: Any] = [
            "type": "approximate",
            "country": s.country,
            "timezone": s.country == "NL" ? "Europe/Amsterdam" : "Europe/Brussels",
        ]
        let city = s.city.trimmingCharacters(in: .whitespaces)
        if !city.isEmpty { location["city"] = city }
        return [
            "type": "web_search_20250305",
            "name": "web_search",
            "max_uses": 4,
            "user_location": location,
        ]
    }

    private static func planTool(dates: [String], includePromos: Bool) -> [String: Any] {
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

        // Elk gerecht één keer beschrijven (meals) en per dag inplannen (days): veel korter antwoord.
        var mealProps: [String: Any] = [:]
        mealProps["id"] = field("string", "Korte code, bv. 'A', 'B', 'C'")
        let slotEnum: [String: Any] = [
            "type": "string",
            "enum": ["ontbijt", "lunch", "diner", "snack"],
            "description": "snack = tussendoor, ook voor of na de training",
        ]
        mealProps["slot"] = slotEnum
        mealProps["name"] = field("string", "Kort met hoeveelheden, bv. '250 g skyr + 40 g havermout + banaan'")
        mealProps["how_to"] = field("string", "Alleen bij avondeten/meal prep: max. 1 korte zin. Anders lege string")
        mealProps["kcal"] = field("number", "kcal")
        mealProps["protein_g"] = field("number", "g eiwit")
        mealProps["carbs_g"] = field("number", "g koolhydraten")
        mealProps["fat_g"] = field("number", "g vet")
        let meal: [String: Any] = [
            "type": "object",
            "additionalProperties": false,
            "required": ["id", "slot", "name", "how_to", "kcal", "protein_g", "carbs_g", "fat_g"],
            "properties": mealProps,
        ]
        var meals = field("array", "Alle verschillende eetmomenten van de week, elk één keer (max. 14). Hergebruik ze in days.")
        meals["items"] = meal

        var entryProps: [String: Any] = [:]
        entryProps["time"] = field("string", "HH:MM")
        entryProps["meal"] = field("string", "id uit meals")
        entryProps["note"] = field("string", "'voor de training', 'na de training' of lege string")
        let entry: [String: Any] = [
            "type": "object",
            "additionalProperties": false,
            "required": ["time", "meal", "note"],
            "properties": entryProps,
        ]
        var dayProps: [String: Any] = [:]
        let dateEnum: [String: Any] = ["type": "string", "enum": dates]
        dayProps["date"] = dateEnum
        dayProps["prep"] = field("string", "Meal prep (1 korte zin) of lege string")
        let schedule: [String: Any] = ["type": "array", "items": entry, "description": "4 à 5 eetmomenten op volgorde van tijd"]
        dayProps["plan"] = schedule
        let day: [String: Any] = [
            "type": "object",
            "additionalProperties": false,
            "required": ["date", "prep", "plan"],
            "properties": dayProps,
        ]
        var days = field("array", "Precies 7 dagen, één per datum")
        days["items"] = day

        var props: [String: Any] = [:]
        var required = ["week_label", "total_eur", "items", "meals", "days", "tips"]
        props["week_label"] = field("string", "Bv. 'Week van 8 december'")
        props["total_eur"] = field("number", "Totaalprijs in euro")
        props["items"] = itemsArray
        props["meals"] = meals
        props["days"] = days
        props["tips"] = field("string", "1 zin met de beste deal of bespaartip")
        if includePromos {
            var promoProps: [String: Any] = [:]
            promoProps["store"] = field("string", "Winkel")
            promoProps["product"] = field("string", "Product en hoeveelheid")
            promoProps["price_eur"] = field("number", "Actieprijs in euro")
            promoProps["promo"] = field("string", "Soort actie, bv. '-30%' of '1+1 gratis'")
            let promo: [String: Any] = [
                "type": "object",
                "additionalProperties": false,
                "required": ["store", "product", "price_eur", "promo"],
                "properties": promoProps,
            ]
            var promos = field("array", "De interessantste folderacties van deze week die je vond (max. 15, kort), zodat ik ze kan onthouden")
            promos["items"] = promo
            props["promos"] = promos
            required.append("promos")
        }

        let schema: [String: Any] = [
            "type": "object",
            "additionalProperties": false,
            "required": required,
            "properties": props,
        ]
        return [
            "name": "save_shopping_plan",
            "description": "Sla de boodschappenlijst en weekplanning op. Roep dit precies één keer aan, als laatste stap.",
            "strict": true,
            "input_schema": schema,
        ]
    }

    // MARK: Prompt

    private static let system = "Je bent een snelle, budgetbewuste boodschappen- en voedingsplanner voor een student die aan krachttraining doet. Je baseert je op de actuele folders van deze week, houdt het budget strikt aan, plant de maaltijden rond de trainingen en zorgt elke week voor variatie. Je schrijft geen uitleg in tekst: je roept meteen save_shopping_plan aan zodra je genoeg weet."

    private static func prompt(_ s: SmartListSettings, profile: Profile, theme: String, dates: [String],
                               promos: [SmartPromo]?, recent: [String], dinners: [String]) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "nl_BE")
        f.dateFormat = "EEEE d MMMM yyyy"
        let land = s.country == "NL" ? "Nederland" : "België"
        let city = s.city.trimmingCharacters(in: .whitespaces)
        let place = city.isEmpty ? land : "\(city), \(land)"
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
            "Maak mijn boodschappenlijst en weekplanning (wanneer ik wat eet) voor 1 persoon, van \(first) t/m \(last).",
            "",
        ]
        if let promos = promos {
            lines.append("FOLDERS: deze acties van deze week zijn al opgezocht. Gebruik ze, je hoeft niet te zoeken:")
            for p in promos.prefix(40) {
                lines.append("- \(p.store): \(p.product) – €\(Fmt.num(p.priceEur, 2))\(p.promo.isEmpty ? "" : " (\(p.promo))")")
            }
        } else {
            lines.append("FOLDERS: zoek met hoogstens 4 korte zoekopdrachten de promoties van DEZE week bij: \(s.stores.joined(separator: ", ")). Zet de interessantste acties in promos.")
        }
        lines += [
            "",
            "BOODSCHAPPEN",
            "- Bouw alles zoveel mogelijk rond de folderacties.",
            "- Budget: absoluut maximum €\(Fmt.num(s.budget)), mik op €\(Fmt.num(target)) of minder.",
            "- Hoeveelheden precies genoeg voor de weekplanning. Max. 25 producten.",
            "",
            "WEEKPLANNING (optimaal voor spieropbouw)",
            "- Dagdoel: ± \(Fmt.num(t.kcal)) kcal, minstens \(Fmt.num(t.p)) g eiwit, ± \(Fmt.num(t.c)) g koolhydraten, ± \(Fmt.num(t.f)) g vet (±10 %).",
            "- 4 à 5 eetmomenten per dag met een vast tijdstip; 25–45 g eiwit per hoofdmaaltijd.",
            "- Trainingsdagen: 1,5 à 2,5 uur vóór de training koolhydraten + wat eiwit (weinig vet); binnen 1 à 2 uur erna 30–45 g eiwit + koolhydraten. Zet dat in note.",
            "- Rustdagen: iets minder koolhydraten, evenveel eiwit. Eiwitrijk moment voor het slapen is welkom.",
            "- Meal prep: 1 à 2 kooksessies per week, vermeld in prep. Hetzelfde ontbijt/tussendoortje meerdere dagen en hetzelfde avondeten 2–3 dagen na elkaar is prima (budget en tijd).",
            "- Beschrijf elk gerecht één keer in meals (max. 14) en plan het in days met zijn id.",
            "- Tijden voor een student: ontbijt ± 7:30–8:30, lunch ± 12:30, avondeten ± 18:30–19:30, tenzij de training iets anders vraagt.",
            "- Thema van de week: \(theme), voor een paar avondmaaltijden.",
        ]
        if s.exam {
            lines.append("- Blok-/examenweek: alles snel en makkelijk (max. 10 min), meal prep en diepvries, regelmatige eetmomenten.")
        }
        if !recent.isEmpty {
            lines.append("- Variatie: deze hoofdproducten had ik recent al, kies waar het kan iets anders: \(recent.joined(separator: ", ")).")
        }
        if !dinners.isEmpty {
            lines.append("- Herhaal deze recente avondmaaltijden niet: \(dinners.joined(separator: "; ")).")
        }
        let wishes = s.wishes.trimmingCharacters(in: .whitespacesAndNewlines)
        if !wishes.isEmpty { lines.append("- Mijn wensen (gaan voor): \(wishes)") }
        lines.append("")
        lines.append("Realistische Belgische/Nederlandse prijzen en voedingswaarden. Hou alle teksten kort. Sla op met save_shopping_plan.")
        return lines.joined(separator: "\n")
    }

    /// Bouwt één aanvraag die zoekt (of de onthouden folders gebruikt) én meteen de lijst + planning oplevert.
    static func buildRequest(settings s: SmartListSettings, profile: Profile, start: Date, promos: [SmartPromo]?) -> ClaudeRequest {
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

        let searching = promos == nil
        var tools: [[String: Any]] = [planTool(dates: dates, includePromos: searching)]
        if searching { tools.insert(searchTool(s), at: 0) }
        let text = prompt(s, profile: profile, theme: theme, dates: dates, promos: promos,
                          recent: Array(recent), dinners: Array(dinners))
        let message: [String: Any] = ["role": "user", "content": text]
        var body: [String: Any] = [
            "model": s.model,
            "max_tokens": 32000,
            "output_config": ["effort": "low"],
            "system": system,
            "tools": tools,
            "messages": [message],
        ]
        // Folders al bekend + Haiku: meteen de lijst laten schrijven (snelst). Opus/Sonnet 5.5 weigeren een geforceerde tool.
        if !searching && s.model.contains("haiku") {
            body["tool_choice"] = ["type": "tool", "name": "save_shopping_plan"]
        } else {
            body["tool_choice"] = ["type": "auto"]
        }
        // Haiku: niet eerst lang nadenken (sneller, en het denkwerk telt mee voor de maximale lengte).
        if s.model.contains("haiku") { body["thinking"] = ["type": "disabled"] }
        if usesFallbacks(s.model) { body["fallbacks"] = "default" }
        return ClaudeRequest(body: body, dates: dates, theme: theme)
    }

    // MARK: Antwoord verwerken

    static func number(_ v: Any?) -> Double {
        if let d = v as? Double { return d }
        if let i = v as? Int { return Double(i) }
        if let n = v as? NSNumber { return n.doubleValue }
        if let s = v as? String { return Double(s.replacingOccurrences(of: ",", with: ".")) ?? 0 }
        return 0
    }

    static func parse(_ input: [String: Any], theme: String, model: String, searches: Int) -> (plan: SmartPlan, promos: [SmartPromo]) {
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
        let slots = Set(Meal.allCases.map { $0.rawValue })
        var library: [String: SmartMeal] = [:]
        for m in input["meals"] as? [[String: Any]] ?? [] {
            guard let id = m["id"] as? String else { continue }
            library[id.trimmingCharacters(in: .whitespaces).lowercased()] = SmartMeal(
                slot: (m["slot"] as? String).flatMap { slots.contains($0) ? $0 : nil } ?? "snack",
                time: "12:00",
                name: m["name"] as? String ?? "Maaltijd",
                note: "",
                howTo: m["how_to"] as? String ?? "",
                kcal: number(m["kcal"]),
                p: number(m["protein_g"]),
                c: number(m["carbs_g"]),
                f: number(m["fat_g"])
            )
        }
        let rawDays = input["days"] as? [[String: Any]] ?? []
        let days = rawDays.map { d -> SmartDay in
            let entries = d["plan"] as? [[String: Any]] ?? []
            let meals = entries.compactMap { e -> SmartMeal? in
                guard let id = e["meal"] as? String, var m = library[id.trimmingCharacters(in: .whitespaces).lowercased()] else { return nil }
                m.time = MealTime.normalize(e["time"] as? String ?? "12:00")
                m.note = e["note"] as? String ?? ""
                return m
            }.sorted { $0.time < $1.time }
            return SmartDay(date: d["date"] as? String ?? "", prep: d["prep"] as? String ?? "", meals: meals)
        }.sorted { $0.date < $1.date }
        let rawPromos = input["promos"] as? [[String: Any]] ?? []
        let promos = rawPromos.map { p in
            SmartPromo(store: p["store"] as? String ?? "", product: p["product"] as? String ?? "",
                       priceEur: number(p["price_eur"]), promo: p["promo"] as? String ?? "")
        }.filter { !$0.product.isEmpty }
        let total = items.reduce(0) { $0 + $1.priceEur }
        let plan = SmartPlan(
            weekLabel: input["week_label"] as? String ?? "Deze week",
            theme: theme,
            totalEur: total > 0 ? total : number(input["total_eur"]),
            items: items,
            days: days,
            tips: input["tips"] as? String ?? "",
            model: model,
            searches: searches
        )
        return (plan, promos)
    }
}

// MARK: - Achtergrond: SmartPlanner
//
// Eén achtergrond-URLSession: iOS maakt de aanvraag af, ook als je de app verlaat (niet wegvegen).
// Als het antwoord binnen is, wordt alles meteen toegepast. App open → weekplanning gaat open;
// app op de achtergrond → melding, tik erop en je zit in je weekplanning.

final class SmartPlanner: NSObject, ObservableObject, URLSessionDataDelegate {
    static let shared = SmartPlanner()
    static let sessionId = "fitlog.claude.weekmenu"

    enum Phase: Equatable {
        case idle, running, failed(String)
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var startedAt: Date? = nil
    @Published private(set) var usedCache = false

    var isRunning: Bool { phase == .running }
    var failureMessage: String? {
        if case .failed(let message) = phase { return message }
        return nil
    }
    /// Door iOS meegegeven als de app op de achtergrond wordt gewekt voor deze sessie.
    var backgroundCompletion: (() -> Void)? = nil

    private struct Job: Codable {
        var taskId: Int
        var started: Date
        var dates: [String]
        var theme: String
        var model: String
        var searched: Bool
        var country: String
        var stores: [String]
        var cost: Double = 0
        var searches: Int = 0
        var attempts: Int = 0
    }

    private static let jobKey = "smartJob"
    private var buffers: [Int: Data] = [:]
    private var session: URLSession!

    private static var bodyURL: URL {
        let fm = FileManager.default
        let dir = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? fm.temporaryDirectory
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("claude-request.json")
    }

    private override init() {
        super.init()
        let config = URLSessionConfiguration.background(withIdentifier: Self.sessionId)
        config.sessionSendsLaunchEvents = true
        config.isDiscretionary = false
        config.timeoutIntervalForRequest = 600
        config.timeoutIntervalForResource = 1800
        session = URLSession(configuration: config, delegate: self, delegateQueue: OperationQueue.main)
        if let job = loadJob() {
            phase = .running
            startedAt = job.started
            usedCache = !job.searched
        }
    }

    /// Zorgt dat de achtergrondsessie (en dus de afhandeling van een lopende aanvraag) actief is.
    func reconnect() {
        _ = session
    }

    // MARK: Starten

    func start(settings s: SmartListSettings, profile: Profile, start: Date, refreshFolders: Bool) {
        guard !isRunning else { return }
        guard let key = KeychainStore.read(), !key.isEmpty else {
            phase = .failed(ClaudeError.noKey.errorDescription ?? "")
            return
        }
        let promos = refreshFolders ? nil : PromoCache.valid(for: s)
        let request = ClaudeShopping.buildRequest(settings: s, profile: profile, start: start, promos: promos)
        do {
            let task = try upload(request.body, model: s.model, apiKey: key)
            let job = Job(taskId: task.taskIdentifier, started: Date(), dates: request.dates, theme: request.theme,
                          model: s.model, searched: promos == nil, country: s.country, stores: s.stores)
            saveJob(job)
            phase = .running
            startedAt = job.started
            usedCache = promos != nil
            task.resume()
        } catch {
            phase = .failed("Kon de aanvraag niet starten: \(error.localizedDescription)")
        }
    }

    func dismissError() {
        if case .failed = phase { phase = .idle }
    }

    private func upload(_ body: [String: Any], model: String, apiKey: String) throws -> URLSessionUploadTask {
        let data = try JSONSerialization.data(withJSONObject: body)
        try data.write(to: Self.bodyURL, options: .atomic)
        var request = URLRequest(url: ClaudeShopping.endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        if ClaudeShopping.usesFallbacks(model) {
            request.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")
        }
        return session.uploadTask(with: request, fromFile: Self.bodyURL)
    }

    // MARK: URLSession

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        buffers[dataTask.taskIdentifier, default: Data()].append(data)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        let data = buffers.removeValue(forKey: task.taskIdentifier) ?? Data()
        guard var job = loadJob(), job.taskId == task.taskIdentifier else { return }
        if let error = error {
            fail("Verbinding met Claude verbroken (\(error.localizedDescription)). Probeer opnieuw.")
            return
        }
        let status = (task.response as? HTTPURLResponse)?.statusCode ?? 0
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        guard status == 200 else {
            let message = ((json["error"] as? [String: Any])?["message"] as? String) ?? String(data: data, encoding: .utf8) ?? ""
            fail(ClaudeError.http(status, message).errorDescription ?? "Fout \(status)")
            return
        }

        let served = json["model"] as? String ?? job.model
        if let usage = json["usage"] as? [String: Any] {
            job.cost += ClaudeShopping.cost(model: served, usage: usage)
            job.searches += ClaudeShopping.searchCount(usage)
        }
        let content = json["content"] as? [[String: Any]] ?? []
        let stop = json["stop_reason"] as? String ?? ""
        if stop == "refusal" { fail(ClaudeError.refusal.errorDescription ?? ""); return }
        if stop == "max_tokens" {
            // Afgebroken: de zoekresultaten houden en om een kortere versie vragen (zonder opnieuw te zoeken).
            guard job.attempts < 2 else { fail(ClaudeError.truncated.errorDescription ?? ""); return }
            // Onvolledige tool-aanroepen weglaten (een zoekopdracht zonder resultaat of de afgebroken lijst).
            let resultIds = Set(content.compactMap { b -> String? in
                (b["type"] as? String)?.hasSuffix("_tool_result") == true ? b["tool_use_id"] as? String : nil
            })
            let kept = content.filter { b in
                let type = b["type"] as? String ?? ""
                if type == "tool_use" { return false }
                if type == "server_tool_use" { return resultIds.contains(b["id"] as? String ?? "") }
                return true
            }
            proceed(job: job, content: kept, stop: stop, container: (json["container"] as? [String: Any])?["id"] as? String,
                    nudge: "Je antwoord werd te lang en is afgebroken. Sla nu meteen een kortere versie op met save_shopping_plan: max. 10 verschillende gerechten in meals, max. 20 producten, max. 10 promos, zeer korte teksten.")
            return
        }

        if let call = content.first(where: { ($0["type"] as? String) == "tool_use" && ($0["name"] as? String) == "save_shopping_plan" }),
           let input = call["input"] as? [String: Any] {
            finish(input, job: job, model: served)
            return
        }
        proceed(job: job, content: content, stop: stop, container: (json["container"] as? [String: Any])?["id"] as? String)
    }

    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        DispatchQueue.main.async {
            self.backgroundCompletion?()
            self.backgroundCompletion = nil
        }
    }

    // MARK: Afhandeling

    /// Geen lijst in het antwoord (zelden): het gesprek ongewijzigd voortzetten.
    private func proceed(job: Job, content: [[String: Any]], stop: String, container: String?, nudge: String? = nil) {
        var job = job
        guard job.attempts < 3, let key = KeychainStore.read(),
              let raw = try? Data(contentsOf: Self.bodyURL),
              var body = (try? JSONSerialization.jsonObject(with: raw)) as? [String: Any],
              var messages = body["messages"] as? [[String: Any]] else {
            fail(ClaudeError.noPlan.errorDescription ?? "")
            return
        }
        let text = nudge ?? "Sla het resultaat nu meteen op met save_shopping_plan."
        if !content.isEmpty {
            messages.append(["role": "assistant", "content": content])
            if stop != "pause_turn" { messages.append(["role": "user", "content": text]) }
        } else if let first = messages.first, let question = first["content"] as? String {
            // Niets bruikbaars terug: dezelfde vraag opnieuw, met de extra aanwijzing erbij.
            messages = [["role": "user", "content": question + "\n\n" + text]]
        } else {
            fail(ClaudeError.noPlan.errorDescription ?? "")
            return
        }
        body["messages"] = messages
        if let container = container { body["container"] = container }
        do {
            let next = try upload(body, model: job.model, apiKey: key)
            job.taskId = next.taskIdentifier
            job.attempts += 1
            saveJob(job)
            next.resume()
        } catch {
            fail(ClaudeError.noPlan.errorDescription ?? "")
        }
    }

    private func finish(_ input: [String: Any], job: Job, model: String) {
        let result = ClaudeShopping.parse(input, theme: job.theme, model: model, searches: job.searches)
        var plan = result.plan
        plan.costUsd = job.cost
        guard !plan.days.isEmpty || !plan.items.isEmpty else {
            fail(ClaudeError.noPlan.errorDescription ?? "")
            return
        }
        if job.searched, !result.promos.isEmpty {
            PromoCache.save(PromoCache(week: PromoCache.weekKey(), country: job.country, stores: job.stores, promos: result.promos))
        }
        SmartPlanHistory.add(plan)
        Store.shared.applySmartPlan(plan)
        clearJob()
        phase = .idle
        startedAt = nil

        if UIApplication.shared.applicationState == .active {
            Store.shared.showMealPlan = true
        } else {
            notify(id: "smartplan-done",
                   title: "Je weekmenu staat klaar 🍽",
                   body: "\(plan.weekLabel): \(plan.days.count) dagen gepland, €\(Fmt.num(plan.totalEur, 2)) aan boodschappen. Tik om te bekijken.")
        }
    }

    private func fail(_ message: String) {
        clearJob()
        phase = .failed(message)
        startedAt = nil
        if UIApplication.shared.applicationState != .active {
            notify(id: "smartplan-failed", title: "Weekmenu niet gelukt", body: message)
        }
    }

    /// Bij het openen van de app: een aanvraag die al lang niets meer doet (app weggeveegd) afsluiten.
    func checkStale() {
        guard let job = loadJob() else { return }
        session.getAllTasks { tasks in
            DispatchQueue.main.async {
                guard let current = self.loadJob(), current.taskId == job.taskId else { return }
                let alive = tasks.contains { $0.taskIdentifier == job.taskId && $0.state == .running }
                let age = Date().timeIntervalSince(job.started)
                if (!alive && age > 900) || age > 1800 {
                    self.fail("De aanvraag werd onderbroken (app weggeveegd?). Probeer opnieuw.")
                }
            }
        }
    }

    private func notify(id: String, title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: nil)) { _ in }
    }

    // MARK: Opslag van de lopende aanvraag

    private func loadJob() -> Job? {
        guard let raw = UserDefaults.standard.data(forKey: Self.jobKey) else { return nil }
        return try? JSONDecoder().decode(Job.self, from: raw)
    }

    private func saveJob(_ job: Job) {
        if let raw = try? JSONEncoder().encode(job) { UserDefaults.standard.set(raw, forKey: Self.jobKey) }
    }

    private func clearJob() {
        UserDefaults.standard.removeObject(forKey: Self.jobKey)
        try? FileManager.default.removeItem(at: Self.bodyURL)
    }
}

extension Store {
    /// Zet de producten op de boodschappenlijst (vorige Claude-producten die je nog niet kocht worden vervangen)
    /// en de maaltijden in je weekplanning.
    func applySmartPlan(_ plan: SmartPlan) {
        data.shopping.removeAll { $0.smart && !$0.checked }
        for item in plan.items {
            let detail = ([item.amount, "€\(Fmt.num(item.priceEur, 2))", item.store] + (item.promo.isEmpty ? [] : [item.promo]))
                .filter { !$0.isEmpty }
                .joined(separator: " · ")
            addShopping(item.name, amount: detail, category: item.category, smart: true)
        }
        applyMealPlan(plan.plannedMeals, prep: plan.prepNotes)
        save()
    }
}

// MARK: - Schermen

/// Lopende aanvraag: met teller. Gebruikt op Vandaag, in de weekplanning en in de slimme weeklijst.
struct PlannerStatusLine: View {
    @ObservedObject private var planner = SmartPlanner.shared

    var body: some View {
        if planner.isRunning, let started = planner.startedAt {
            HStack(spacing: 12) {
                ProgressView().tint(.white)
                VStack(alignment: .leading, spacing: 2) {
                    Text(planner.usedCache ? "Claude maakt je weekmenu…" : "Claude bekijkt de folders en maakt je weekmenu…")
                        .font(.subheadline.weight(.semibold))
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        Text("\(Fmt.clock(context.date.timeIntervalSince(started))) · je mag de app verlaten, je krijgt een melding")
                            .font(.caption)
                            .foregroundStyle(Theme.text2)
                            .monospacedDigit()
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 2)
        }
    }
}

/// Kaart voor het Vandaag-scherm terwijl Claude bezig is.
struct PlannerBanner: View {
    @ObservedObject private var planner = SmartPlanner.shared

    var body: some View {
        if planner.isRunning {
            PlannerStatusLine().card()
        }
    }
}

/// Samenvatting van het laatste weekmenu (bovenaan de weekplanning).
struct SmartPlanSummary: View {
    let plan: SmartPlan
    var budget: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(plan.weekLabel).font(.headline)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("€\(Fmt.num(plan.totalEur, 2))").font(.title2.weight(.bold)).monospacedDigit()
                Text("boodschappen · max. €\(Fmt.num(budget))")
                    .foregroundStyle(plan.totalEur > budget ? Theme.red : Theme.text2)
            }
            Text(meta).font(.caption).foregroundStyle(Theme.text2)
            if !plan.tips.isEmpty {
                Text(plan.tips).font(.subheadline).foregroundStyle(Theme.text2)
            }
        }
        .padding(.vertical, 4)
    }

    private var meta: String {
        var parts = ["Thema: \(plan.theme)", "\(plan.items.count) producten"]
        if plan.costUsd > 0 { parts.append("Claude kostte $\(Fmt.num(plan.costUsd, 3))") }
        return parts.joined(separator: " · ")
    }
}

struct SmartShoppingView: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var planner = SmartPlanner.shared
    @State private var settings = SmartListSettings.load()
    @State private var keyInput = ""
    @State private var hasKey = KeychainStore.read() != nil
    @State private var startDate = SmartShoppingView.defaultStart()
    @State private var refreshFolders = false
    @State private var lastPlan: SmartPlan? = SmartPlanHistory.load().first
    @State private var cachedPromos: Int = 0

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
            statusSection
            generateSection
            budgetSection
            weekSection
            claudeSection
        }
        .scrollContentBackground(.hidden)
        .background(Theme.bg)
        .navigationTitle("Slimme weeklijst")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { refreshInfo() }
        .onChange(of: settings) { _, newValue in
            newValue.save()
            refreshInfo()
        }
        .onChange(of: planner.phase) { _, _ in refreshInfo() }
    }

    private func refreshInfo() {
        lastPlan = SmartPlanHistory.load().first
        cachedPromos = PromoCache.valid(for: settings)?.count ?? 0
    }

    @ViewBuilder
    private var statusSection: some View {
        if planner.isRunning {
            Section { PlannerStatusLine() }
                .listRowBackground(Theme.card)
        } else if let message = planner.failureMessage {
            Section {
                Text(message).foregroundStyle(Theme.red)
                Button("Oké") { planner.dismissError() }
            }
            .listRowBackground(Theme.card)
        }
        if let plan = lastPlan, !planner.isRunning {
            Section("Laatste weekmenu") {
                SmartPlanSummary(plan: plan, budget: settings.budget)
                NavigationLink { MealPlanView() } label: {
                    Label("Bekijk je weekplanning", systemImage: "calendar")
                }
                NavigationLink { ShoppingView() } label: {
                    Label("Boodschappenlijst", systemImage: "cart")
                }
            }
            .listRowBackground(Theme.card)
        }
    }

    private var costHint: String {
        SmartListSettings.models.first { $0.id == settings.model }?.cost ?? ""
    }

    private var generateSection: some View {
        Section {
            Button {
                GymReminders.requestPermission { _ in }
                planner.start(settings: settings, profile: store.data.profile, start: startDate, refreshFolders: refreshFolders)
                refreshFolders = false
            } label: {
                Label(lastPlan == nil ? "Maak mijn weekmenu" : "Nieuw weekmenu maken", systemImage: "sparkles")
            }
            .buttonStyle(.primary)
            .disabled(planner.isRunning || !hasKey || settings.stores.isEmpty)
        } footer: {
            Text(hasKey
                 ? "\(costHint). Klaar = meteen in je weekplanning en op je boodschappenlijst."
                 : "Vul onderaan eerst je Claude API-sleutel in.")
        }
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets())
    }

    private var budgetSection: some View {
        Section {
            Stepper("Max. budget: €\(Fmt.num(settings.budget))", value: $settings.budget, in: 20...150, step: 5)
            ForEach(SmartListSettings.allStores, id: \.self) { shop in
                Toggle(shop, isOn: storeBinding(shop))
            }
            if cachedPromos > 0 {
                Toggle("Folders opnieuw zoeken", isOn: $refreshFolders)
            }
        } header: {
            Text("Budget & winkels")
        } footer: {
            if cachedPromos > 0 {
                Text("\(cachedPromos) folderacties van deze week zijn al bekend: een nieuw weekmenu hoeft niet opnieuw te zoeken (sneller en bijna gratis).")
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
}
