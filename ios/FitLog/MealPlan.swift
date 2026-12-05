import SwiftUI
import UserNotifications

// MARK: - Weekplanning: wanneer eet je wat
//
// De slimme weeklijst van Claude levert per dag eetmomenten met een tijd en macro's.
// Die komen hier in je planning: op Vandaag zie je wat je nu moet eten, bij Voeding staan ze klaar
// per maaltijd, en met één tik zet je een maaltijd in je voedingsdagboek. Optioneel: een melding per maaltijd.

struct PlannedMeal: Codable, Identifiable, Hashable {
    var id: String = UUID().uuidString
    var date: String          // yyyy-MM-dd
    var time: String          // HH:mm
    var meal: String = "snack" // Meal.rawValue
    var name: String
    var note: String = ""     // bv. "voor de training"
    var howTo: String = ""
    var kcal: Double = 0
    var p: Double = 0
    var c: Double = 0
    var f: Double = 0
    var loggedId: String? = nil // FoodEntry.id zodra gelogd
}

struct PrepNote: Codable, Hashable {
    var date: String
    var text: String
}

extension PlannedMeal {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: c.value(.id, UUID().uuidString),
            date: try c.decode(String.self, forKey: .date),
            time: MealTime.normalize(c.value(.time, "12:00")),
            meal: c.value(.meal, "snack"),
            name: c.value(.name, "Maaltijd"),
            note: c.value(.note, ""),
            howTo: c.value(.howTo, ""),
            kcal: c.value(.kcal, 0),
            p: c.value(.p, 0),
            c: c.value(.c, 0),
            f: c.value(.f, 0),
            loggedId: c.opt(.loggedId)
        )
    }
}

enum MealTime {
    /// "7.30", "7:30" of "07:30" → "07:30".
    static func normalize(_ raw: String) -> String {
        let parts = raw.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: ".", with: ":")
            .replacingOccurrences(of: "u", with: ":")
            .split(separator: ":")
        guard let first = parts.first, let h = Int(first), (0..<24).contains(h) else { return "12:00" }
        let m = parts.count > 1 ? (Int(parts[1].prefix(2)) ?? 0) : 0
        return String(format: "%02d:%02d", h, min(max(m, 0), 59))
    }

    static func minutes(_ time: String) -> Int {
        let p = time.split(separator: ":").compactMap { Int($0) }
        return (p.first ?? 12) * 60 + (p.count > 1 ? p[1] : 0)
    }

    static var nowMinutes: Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }
}

extension Store {
    func plannedMeals(_ date: String) -> [PlannedMeal] {
        data.mealPlan.filter { $0.date == date }.sorted { $0.time < $1.time }
    }

    func prepNote(_ date: String) -> String? {
        data.mealPrep.first { $0.date == date && !$0.text.isEmpty }?.text
    }

    func isLogged(_ m: PlannedMeal) -> Bool {
        guard let id = m.loggedId else { return false }
        return data.foodLog.contains { $0.id == id }
    }

    /// Eerstvolgende maaltijd van vandaag die nog niet gelogd is (tot 45 min na het geplande tijdstip).
    var nextPlannedMeal: PlannedMeal? {
        let now = MealTime.nowMinutes
        return plannedMeals(Day.today).first { !isLogged($0) && MealTime.minutes($0.time) >= now - 45 }
    }

    /// Vervangt de planning voor de dagen in dit nieuwe plan; oude dagen (>14 dagen) worden opgeruimd.
    func applyMealPlan(_ meals: [PlannedMeal], prep: [PrepNote]) {
        let dates = Set(meals.map { $0.date })
        let oldest = Day.add(Day.today, days: -14)
        data.mealPlan.removeAll { dates.contains($0.date) || $0.date < oldest }
        data.mealPrep.removeAll { dates.contains($0.date) || $0.date < oldest }
        data.mealPlan.append(contentsOf: meals)
        data.mealPlan.sort { ($0.date, $0.time) < ($1.date, $1.time) }
        data.mealPrep.append(contentsOf: prep.filter { !$0.text.isEmpty })
        MealReminders.reschedule(data)
    }

    /// Gegeten? Zet hem in je voedingsdagboek (of haal hem er weer uit).
    func toggleLogged(_ m: PlannedMeal) {
        guard let i = data.mealPlan.firstIndex(where: { $0.id == m.id }) else { return }
        if isLogged(m), let id = m.loggedId {
            data.foodLog.removeAll { $0.id == id }
            data.mealPlan[i].loggedId = nil
        } else {
            let entry = FoodEntry(date: m.date, meal: m.meal, name: m.name, kcal: m.kcal.rounded(),
                                  p: (m.p * 10).rounded() / 10, c: (m.c * 10).rounded() / 10, f: (m.f * 10).rounded() / 10)
            data.foodLog.append(entry)
            data.mealPlan[i].loggedId = entry.id
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["meal-\(m.id)"])
        }
    }

    func removePlanned(_ ids: [String]) {
        data.mealPlan.removeAll { ids.contains($0.id) }
        MealReminders.reschedule(data)
    }

    func clearMealPlan() {
        data.mealPlan.removeAll()
        data.mealPrep.removeAll()
        MealReminders.reschedule(data)
    }
}

// MARK: - Meldingen per maaltijd

enum MealReminders {
    private struct Pending {
        let id: String
        let comps: DateComponents
        let title: String
        let body: String
    }

    /// Plant een melding op het tijdstip van elke geplande maaltijd die nog moet komen (max. 24, iOS houdt er 64 bij).
    static func reschedule(_ data: AppData) {
        let cal = Calendar.current
        let now = Date()
        var pending: [Pending] = []
        if data.profile.mealReminders {
            let logged = Set(data.foodLog.map { $0.id })
            let meals = data.mealPlan
                .filter { m in !(m.loggedId.map { logged.contains($0) } ?? false) }
                .sorted { ($0.date, $0.time) < ($1.date, $1.time) }
            for m in meals {
                var comps = cal.dateComponents([.year, .month, .day], from: Day.date(m.date))
                let mins = MealTime.minutes(m.time)
                comps.hour = mins / 60
                comps.minute = mins % 60
                guard let fire = cal.date(from: comps), fire > now else { continue }
                let label = Meal(rawValue: m.meal)?.label ?? "Eten"
                let title = m.note.isEmpty ? "\(label) · \(m.time)" : "\(label) · \(m.note)"
                let body = "\(m.name) – \(Fmt.num(m.kcal)) kcal, \(Fmt.num(m.p)) g eiwit"
                pending.append(Pending(id: "meal-\(m.id)", comps: comps, title: title, body: body))
                if pending.count >= 24 { break }
            }
        }

        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let old = requests.map { $0.identifier }.filter { $0.hasPrefix("meal-") }
            center.removePendingNotificationRequests(withIdentifiers: old)
            for p in pending {
                let content = UNMutableNotificationContent()
                content.title = p.title
                content.body = p.body
                content.sound = .default
                let trigger = UNCalendarNotificationTrigger(dateMatching: p.comps, repeats: false)
                center.add(UNNotificationRequest(identifier: p.id, content: content, trigger: trigger)) { _ in }
            }
        }
    }
}

// MARK: - Schermen

/// Eén geplande maaltijd met een vinkje om hem te loggen.
struct PlannedMealRow: View {
    @EnvironmentObject var store: Store
    let meal: PlannedMeal
    var showHowTo = true
    var highlight = false

    var body: some View {
        let logged = store.isLogged(meal)
        HStack(alignment: .top, spacing: 12) {
            Text(meal.time)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(highlight ? Theme.red : Theme.text2)
                .frame(width: 48, alignment: .leading)
            VStack(alignment: .leading, spacing: 3) {
                Text(meal.name)
                    .strikethrough(logged)
                    .foregroundStyle(logged ? Theme.text3 : Color.white)
                Text(meta)
                    .font(.caption)
                    .foregroundStyle(Theme.text2)
                if showHowTo && !logged && !meal.howTo.isEmpty {
                    Text(meal.howTo)
                        .font(.caption)
                        .foregroundStyle(Theme.text3)
                }
            }
            Spacer(minLength: 4)
            Button { store.toggleLogged(meal) } label: {
                Image(systemName: logged ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(logged ? Theme.red : Theme.text2)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(logged ? "Toch niet gegeten" : "Gegeten: zet in voedingsdagboek")
        }
        .padding(.vertical, 2)
    }

    private var meta: String {
        var parts = [Meal(rawValue: meal.meal)?.label ?? "Eten"]
        if !meal.note.isEmpty { parts.append(meal.note) }
        parts.append("\(Fmt.num(meal.kcal)) kcal · \(Fmt.num(meal.p)) g eiwit")
        return parts.joined(separator: " · ")
    }
}

/// Kaart op het Vandaag-scherm.
struct TodayMealsCard: View {
    @EnvironmentObject var store: Store

    var body: some View {
        let meals = store.plannedMeals(Day.today)
        if !meals.isEmpty {
            let next = store.nextPlannedMeal
            let eaten = meals.filter { store.isLogged($0) }.count
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Eten vandaag").font(.headline)
                    Text("\(eaten)/\(meals.count)").font(.subheadline).foregroundStyle(Theme.text2).monospacedDigit()
                    Spacer()
                    NavigationLink("Week") { MealPlanView() }.font(.subheadline)
                }
                ForEach(meals) { m in
                    PlannedMealRow(meal: m, showHowTo: m.id == next?.id, highlight: m.id == next?.id)
                }
                if let prep = store.prepNote(Day.today) {
                    Label(prep, systemImage: "fork.knife")
                        .font(.caption)
                        .foregroundStyle(Theme.text2)
                }
            }
            .card()
        }
    }
}

/// De hele week: per dag de eetmomenten, met meal prep en dagtotalen.
struct MealPlanView: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var planner = SmartPlanner.shared
    @State private var confirmClear = false
    @State private var latest: SmartPlan? = nil
    @State private var budget: Double = 50

    private var dates: [String] {
        Set(store.data.mealPlan.map { $0.date }).filter { $0 >= Day.today }.sorted()
    }

    var body: some View {
        List {
            if planner.isRunning {
                Section { PlannerStatusLine() }
                    .listRowBackground(Theme.card)
            }
            if let plan = latest, plan.lastDate >= Day.today {
                Section {
                    SmartPlanSummary(plan: plan, budget: budget)
                    NavigationLink { ShoppingView() } label: {
                        Label("Boodschappenlijst (\(plan.items.count) producten)", systemImage: "cart")
                    }
                }
                .listRowBackground(Theme.card)
            }
            Section {
                Toggle(isOn: remindersBinding) {
                    Label("Melding bij elke maaltijd", systemImage: "bell.badge")
                }
            } footer: {
                Text("Tik op het rondje als je iets gegeten hebt: het komt dan meteen in je voedingsdagboek.")
            }
            .listRowBackground(Theme.card)

            if dates.isEmpty {
                Section {
                    Text("Nog geen weekplanning. Laat Claude er een maken op basis van de folders van deze week.")
                        .foregroundStyle(Theme.text2)
                    NavigationLink { SmartShoppingView() } label: {
                        Label("Slimme weeklijst met Claude", systemImage: "sparkles")
                    }
                }
                .listRowBackground(Theme.card)
            } else {
                ForEach(dates, id: \.self) { date in
                    daySection(date)
                }
                Section {
                    NavigationLink { SmartShoppingView() } label: {
                        Label("Nieuwe week plannen", systemImage: "sparkles")
                    }
                    Button("Planning wissen", role: .destructive) { confirmClear = true }
                }
                .listRowBackground(Theme.card)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.bg)
        .navigationTitle("Weekplanning")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { reload() }
        .onChange(of: planner.phase) { _, _ in reload() }
        .confirmationDialog("Hele weekplanning wissen?", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("Wissen", role: .destructive) { store.clearMealPlan() }
            Button("Annuleer", role: .cancel) {}
        }
    }

    private func reload() {
        latest = SmartPlanHistory.load().first
        budget = SmartListSettings.load().budget
    }

    private var remindersBinding: Binding<Bool> {
        Binding(
            get: { store.data.profile.mealReminders },
            set: { on in
                if on {
                    GymReminders.requestPermission { ok in
                        store.data.profile.mealReminders = ok
                        MealReminders.reschedule(store.data)
                    }
                } else {
                    store.data.profile.mealReminders = false
                    MealReminders.reschedule(store.data)
                }
            }
        )
    }

    private func isGymDay(_ date: String) -> Bool {
        store.data.profile.gymDays.contains(Calendar.current.component(.weekday, from: Day.date(date)) - 1)
    }

    private func dayTitle(_ date: String) -> String {
        let long = Day.long(date).capitalized
        return date == Day.today ? "Vandaag · \(long)" : long
    }

    private func daySection(_ date: String) -> some View {
        let meals = store.plannedMeals(date)
        let kcal = meals.reduce(0) { $0 + $1.kcal }
        let protein = meals.reduce(0) { $0 + $1.p }
        let next = date == Day.today ? store.nextPlannedMeal : nil
        return Section {
            if let prep = store.prepNote(date) {
                Label(prep, systemImage: "fork.knife")
                    .font(.subheadline)
                    .foregroundStyle(Theme.text2)
            }
            ForEach(meals) { m in
                PlannedMealRow(meal: m, highlight: m.id == next?.id)
            }
            .onDelete { offsets in
                store.removePlanned(offsets.map { meals[$0].id })
            }
        } header: {
            HStack(spacing: 6) {
                Text(dayTitle(date))
                if isGymDay(date) {
                    Image(systemName: "dumbbell.fill").foregroundStyle(Theme.red)
                }
                Spacer()
                Text("\(Fmt.num(kcal)) kcal · \(Fmt.num(protein)) g eiwit").monospacedDigit()
            }
        }
        .listRowBackground(Theme.card)
    }
}
