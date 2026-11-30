import Foundation
import Combine

struct Nutri {
    var kcal: Double = 0
    var p: Double = 0
    var c: Double = 0
    var f: Double = 0
    var count: Int = 0
}

struct Bests {
    var kg: Double = 0
    var e1rm: Double = 0
    var reps: Double = 0
    var volume: Double = 0
    var seconds: Double = 0
    var km: Double = 0
}

struct Suggestion {
    let kg: Double
    let text: String
}

enum SetToggleResult {
    case checked(ExerciseType)
    case unchecked
    case invalid(String)
}

enum ImportError: LocalizedError {
    case invalid
    var errorDescription: String? { "Dit bestand is geen geldige FitLog-back-up." }
}

private func round1(_ v: Double) -> Double { (v * 10).rounded() / 10 }

/// Centrale opslag. Alles staat lokaal op de iPhone in één JSON-bestand (geen account, geen server).
final class Store: ObservableObject {
    @Published var data: AppData
    @Published var showWorkout = false
    @Published var finishedWorkout: Workout? = nil

    private var saveCancellable: AnyCancellable?
    private let fileURL: URL

    init() {
        let fm = FileManager.default
        let dir = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? fm.temporaryDirectory
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("fitlog.json")
        if let raw = try? Data(contentsOf: fileURL), let decoded = try? JSONDecoder().decode(AppData.self, from: raw) {
            data = decoded
        } else {
            data = AppData()
        }
        // Automatisch opslaan, kort na elke wijziging.
        saveCancellable = $data
            .dropFirst()
            .debounce(for: .milliseconds(400), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.save() }
    }

    func save() {
        do {
            let encoded = try JSONEncoder().encode(data)
            try encoded.write(to: fileURL, options: .atomic)
        } catch {
            print("FitLog: opslaan mislukt: \(error)")
        }
    }

    // MARK: - Back-up

    func exportData() -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return (try? encoder.encode(data)) ?? Data()
    }

    /// Importeert een back-up van deze app of van de FitLog-webapp.
    func importData(_ raw: Data) throws {
        guard let object = try? JSONSerialization.jsonObject(with: raw) as? [String: Any], object["profile"] != nil else {
            throw ImportError.invalid
        }
        data = try JSONDecoder().decode(AppData.self, from: raw)
        save()
    }

    func resetAll() {
        data = AppData()
        save()
    }

    // MARK: - Oefeningen

    private static let exerciseIndex: [String: Exercise] = Dictionary(uniqueKeysWithValues: Library.exercises.map { ($0.id, $0) })

    var allExercises: [Exercise] { Library.exercises + data.customExercises }

    func exercise(_ id: String) -> Exercise {
        if let ex = Store.exerciseIndex[id] { return ex }
        if let ex = data.customExercises.first(where: { $0.id == id }) { return ex }
        return Exercise(id: id, name: "Onbekende oefening", muscle: "", type: .weight)
    }

    @discardableResult
    func addCustomExercise(name: String, muscle: String, type: ExerciseType) -> Exercise {
        let ex = Exercise(id: "custom-" + UUID().uuidString, name: name, muscle: muscle, type: type, custom: true)
        data.customExercises.append(ex)
        return ex
    }

    /// Geschatte 1RM (Epley).
    static func e1rm(_ kg: Double?, _ reps: Double?) -> Double {
        guard let kg = kg, let reps = reps, kg > 0, reps > 0 else { return 0 }
        return reps == 1 ? kg : kg * (1 + reps / 30)
    }

    func volume(_ w: Workout) -> Double {
        var total: Double = 0
        for ex in w.exercises {
            let type = exercise(ex.exId).type
            guard type == .weight || type == .reps else { continue }
            for s in ex.sets where s.done && !s.warmup {
                total += (s.kg ?? 0) * (s.reps ?? 0)
            }
        }
        return total
    }

    func setCount(_ w: Workout) -> Int {
        var n = 0
        for ex in w.exercises { n += ex.sets.filter { $0.done }.count }
        return n
    }

    /// Sets van de vorige keer dat je deze oefening deed (kolom "Vorige").
    func previousSets(_ exId: String, before: Double = .infinity) -> [WorkoutSet] {
        let sorted = data.workouts.sorted { $0.start > $1.start }
        for w in sorted where w.start < before {
            if let ex = w.exercises.first(where: { $0.exId == exId }) {
                let done = ex.sets.filter { $0.done && !$0.warmup }
                if !done.isEmpty { return done }
            }
        }
        return []
    }

    func bests(_ exId: String, before: Double = .infinity, excluding: String? = nil) -> Bests {
        var b = Bests()
        for w in data.workouts where w.start < before && w.id != excluding {
            for ex in w.exercises where ex.exId == exId {
                for s in ex.sets where s.done && !s.warmup {
                    b.kg = max(b.kg, s.kg ?? 0)
                    b.reps = max(b.reps, s.reps ?? 0)
                    b.e1rm = max(b.e1rm, Store.e1rm(s.kg, s.reps))
                    b.volume = max(b.volume, (s.kg ?? 0) * (s.reps ?? 0))
                    b.seconds = max(b.seconds, s.seconds ?? 0)
                    b.km = max(b.km, s.km ?? 0)
                }
            }
        }
        return b
    }

    /// Persoonlijke records in een (net afgeronde) training.
    func findPRs(_ w: Workout) -> [PR] {
        var prs: [PR] = []
        for ex in w.exercises {
            let info = exercise(ex.exId)
            let hadHistory = data.workouts.contains { other in
                other.id != w.id && other.start < w.start && other.exercises.contains { e in
                    e.exId == ex.exId && e.sets.contains { $0.done }
                }
            }
            guard hadHistory else { continue } // eerste keer telt niet als record
            let prev = bests(ex.exId, before: w.start, excluding: w.id)
            var best: PR? = nil
            for s in ex.sets where s.done && !s.warmup {
                switch info.type {
                case .weight:
                    let label = "\(Fmt.kg(s.kg ?? 0)) kg × \(Fmt.num(s.reps ?? 0))"
                    if (s.kg ?? 0) > prev.kg {
                        best = PR(exId: ex.exId, label: label, kind: "Zwaarste gewicht")
                    } else if best == nil && Store.e1rm(s.kg, s.reps) > prev.e1rm + 0.01 {
                        best = PR(exId: ex.exId, label: label, kind: "Beste set (e1RM)")
                    }
                case .reps:
                    if (s.reps ?? 0) > prev.reps {
                        best = PR(exId: ex.exId, label: "\(Fmt.num(s.reps ?? 0)) herhalingen", kind: "Meeste herhalingen")
                    }
                case .time:
                    if (s.seconds ?? 0) > prev.seconds {
                        best = PR(exId: ex.exId, label: "\(Fmt.num(s.seconds ?? 0)) sec", kind: "Langste tijd")
                    }
                case .cardio:
                    if (s.km ?? 0) > prev.km {
                        best = PR(exId: ex.exId, label: "\(Fmt.num(s.km ?? 0, 1)) km", kind: "Langste afstand")
                    }
                }
            }
            if let best = best { prs.append(best) }
        }
        return prs
    }

    // MARK: - Actieve training

    static func nowMs() -> Double { Date().timeIntervalSince1970 * 1000 }

    func startWorkout(name: String, exercises: [WorkoutExercise] = []) {
        if data.activeWorkout == nil {
            data.activeWorkout = Workout(name: name, date: Day.today, start: Store.nowMs(), exercises: exercises)
        }
        showWorkout = true
        RestTimer.requestPermission()
    }

    func startEmpty() {
        let hour = Calendar.current.component(.hour, from: Date())
        startWorkout(name: hour < 12 ? "Ochtendtraining" : hour < 18 ? "Middagtraining" : "Avondtraining")
    }

    func startTemplate(_ t: Template) {
        let exercises = t.exercises.map { te in
            WorkoutExercise(exId: te.exId, target: te.reps, sets: (0..<max(1, te.sets)).map { _ in WorkoutSet() })
        }
        startWorkout(name: t.name, exercises: exercises)
    }

    func repeatWorkout(_ w: Workout) {
        let exercises = w.exercises.map { e in
            WorkoutExercise(exId: e.exId, target: e.target, sets: e.sets.filter { !$0.warmup }.map { _ in WorkoutSet() })
        }
        startWorkout(name: w.name, exercises: exercises)
    }

    func updateActive(_ change: (inout Workout) -> Void) {
        guard var w = data.activeWorkout else { return }
        change(&w)
        data.activeWorkout = w
    }

    func updateSet(exercise exId: String, set setId: String, _ change: (inout WorkoutSet) -> Void) {
        guard var w = data.activeWorkout,
              let ei = w.exercises.firstIndex(where: { $0.id == exId }),
              let si = w.exercises[ei].sets.firstIndex(where: { $0.id == setId }) else { return }
        change(&w.exercises[ei].sets[si])
        data.activeWorkout = w
    }

    func addExercise(_ exId: String) {
        updateActive { w in
            w.exercises.append(WorkoutExercise(exId: exId, target: nil, sets: [WorkoutSet(), WorkoutSet(), WorkoutSet()]))
        }
    }

    func replaceExercise(_ id: String, with exId: String) {
        updateActive { w in
            if let i = w.exercises.firstIndex(where: { $0.id == id }) { w.exercises[i].exId = exId }
        }
    }

    func removeExercise(_ id: String) {
        updateActive { w in w.exercises.removeAll { $0.id == id } }
    }

    func moveExercise(_ id: String, by offset: Int) {
        updateActive { w in
            guard let i = w.exercises.firstIndex(where: { $0.id == id }) else { return }
            let j = i + offset
            guard j >= 0, j < w.exercises.count else { return }
            w.exercises.swapAt(i, j)
        }
    }

    func addSet(exercise exId: String) {
        updateActive { w in
            guard let ei = w.exercises.firstIndex(where: { $0.id == exId }) else { return }
            var s = WorkoutSet()
            if let last = w.exercises[ei].sets.last, last.done {
                s.kg = last.kg
                s.reps = last.reps
                s.seconds = last.seconds
                s.minutes = last.minutes
                s.km = last.km
            }
            w.exercises[ei].sets.append(s)
        }
    }

    func deleteSet(exercise exId: String, set setId: String) {
        updateActive { w in
            guard let ei = w.exercises.firstIndex(where: { $0.id == exId }) else { return }
            w.exercises[ei].sets.removeAll { $0.id == setId }
        }
    }

    func toggleWarmup(exercise exId: String, set setId: String) {
        updateSet(exercise: exId, set: setId) { $0.warmup.toggle() }
    }

    /// Hoeveelste werkset (warming-ups niet meegeteld).
    func workingIndex(of setId: String, in ex: WorkoutExercise) -> Int {
        guard let idx = ex.sets.firstIndex(where: { $0.id == setId }) else { return 0 }
        return ex.sets[..<idx].filter { !$0.warmup }.count
    }

    /// Progressive overload: haalde je vorige keer overal je doel, dan +2,5 kg (benen/deadlift +5 kg).
    func suggestion(for ex: WorkoutExercise, start: Double) -> Suggestion? {
        let info = exercise(ex.exId)
        guard info.type == .weight, let target = ex.target else { return nil }
        let prev = previousSets(ex.exId, before: start)
        guard !prev.isEmpty else { return nil }
        let top = prev.map { $0.kg ?? 0 }.max() ?? 0
        let working = prev.filter { ($0.kg ?? 0) == top }
        guard top > 0, working.allSatisfy({ ($0.reps ?? 0) >= target }) else { return nil }
        let step: Double = (["Benen", "Billen"].contains(info.muscle) || ex.exId == "deadlift") ? 5 : 2.5
        return Suggestion(kg: top + step, text: "Vorige keer \(Fmt.num(target)) reps op \(Fmt.kg(top)) kg gehaald: probeer \(Fmt.kg(top + step)) kg")
    }

    /// Grijze voorbeeldwaarden in lege velden (vorige keer, doel of suggestie).
    func placeholder(for ex: WorkoutExercise, workingIndex: Int, start: Double) -> WorkoutSet {
        let info = exercise(ex.exId)
        let prev = previousSets(ex.exId, before: start)
        let p: WorkoutSet = workingIndex < prev.count ? prev[workingIndex] : (prev.last ?? WorkoutSet())
        var out = WorkoutSet(kg: p.kg, reps: p.reps, seconds: p.seconds, minutes: p.minutes, km: p.km)
        let sug = suggestion(for: ex, start: start)
        if let target = ex.target {
            switch info.type {
            case .time:
                if out.seconds == nil { out.seconds = target }
            case .weight, .reps:
                if sug != nil || out.reps == nil { out.reps = target }
            case .cardio:
                break
            }
        }
        if let sug = sug { out.kg = sug.kg }
        return out
    }

    func copyPrevious(exercise exId: String, set setId: String) {
        guard let w = data.activeWorkout, let ex = w.exercises.first(where: { $0.id == exId }) else { return }
        let prev = previousSets(ex.exId, before: w.start)
        let idx = workingIndex(of: setId, in: ex)
        guard idx < prev.count else { return }
        let p = prev[idx]
        updateSet(exercise: exId, set: setId) { s in
            s.kg = p.kg
            s.reps = p.reps
            s.seconds = p.seconds
            s.minutes = p.minutes
            s.km = p.km
        }
    }

    /// Set afvinken. Lege velden worden gevuld met de voorbeeldwaarden.
    func toggleSet(exercise exId: String, set setId: String) -> SetToggleResult {
        guard let w = data.activeWorkout,
              let ex = w.exercises.first(where: { $0.id == exId }),
              let s = ex.sets.first(where: { $0.id == setId }) else { return .invalid("") }
        if s.done {
            updateSet(exercise: exId, set: setId) { $0.done = false }
            return .unchecked
        }
        let info = exercise(ex.exId)
        let ph = placeholder(for: ex, workingIndex: s.warmup ? 0 : workingIndex(of: setId, in: ex), start: w.start)
        var filled = s
        switch info.type {
        case .weight, .reps:
            if filled.kg == nil { filled.kg = ph.kg }
            if filled.reps == nil { filled.reps = ph.reps }
        case .time:
            if filled.seconds == nil { filled.seconds = ph.seconds }
        case .cardio:
            if filled.minutes == nil { filled.minutes = ph.minutes }
            if filled.km == nil { filled.km = ph.km }
        }
        let ok: Bool
        switch info.type {
        case .weight: ok = (filled.reps ?? 0) > 0 && filled.kg != nil
        case .reps: ok = (filled.reps ?? 0) > 0
        case .time: ok = (filled.seconds ?? 0) > 0
        case .cardio: ok = (filled.minutes ?? 0) > 0 || (filled.km ?? 0) > 0
        }
        filled.done = ok
        let result = filled
        updateSet(exercise: exId, set: setId) { $0 = result }
        if ok { return .checked(info.type) }
        return .invalid(info.type == .weight ? "Vul gewicht en herhalingen in" : "Vul eerst de set in")
    }

    /// Slaat de training op (alleen afgevinkte sets) en geeft hem terug voor de samenvatting.
    func finishWorkout() -> Workout? {
        guard var w = data.activeWorkout else { return nil }
        w.end = Store.nowMs()
        w.exercises = w.exercises
            .map { e -> WorkoutExercise in
                var copy = e
                copy.sets = e.sets.filter { $0.done }
                return copy
            }
            .filter { !$0.sets.isEmpty }
        w.prs = findPRs(w)
        data.workouts.append(w)
        data.activeWorkout = nil
        showWorkout = false
        save()
        return w
    }

    func discardWorkout() {
        data.activeWorkout = nil
        showWorkout = false
    }

    func deleteWorkout(_ id: String) {
        data.workouts.removeAll { $0.id == id }
    }

    // MARK: - Schema's

    func saveTemplate(_ t: Template) {
        if let i = data.templates.firstIndex(where: { $0.id == t.id }) {
            data.templates[i] = t
        } else {
            data.templates.append(t)
        }
    }

    func deleteTemplate(_ id: String) {
        data.templates.removeAll { $0.id == id }
    }

    func saveAsTemplate(_ w: Workout) {
        let exercises = w.exercises.map { e -> TemplateExercise in
            let working = e.sets.filter { !$0.warmup }
            let type = exercise(e.exId).type
            var reps: Double? = nil
            if type == .time { reps = working.map { $0.seconds ?? 0 }.max() }
            if type == .weight || type == .reps { reps = working.map { $0.reps ?? 0 }.max() }
            return TemplateExercise(exId: e.exId, sets: max(1, working.count), reps: reps)
        }
        data.templates.append(Template(name: w.name, exercises: exercises))
    }

    // MARK: - Voeding

    private static let baseIndex: [String: Food] = Dictionary(uniqueKeysWithValues: Library.baseFoods.map { ($0.id, $0) })

    func food(_ id: String) -> Food? {
        data.foods[id] ?? Store.baseIndex[id]
    }

    var localFoods: [Food] {
        let custom = Array(data.foods.values)
        let ids = Set(custom.map { $0.id })
        return custom + Library.baseFoods.filter { !ids.contains($0.id) }
    }

    func saveFood(_ f: Food) {
        data.foods[f.id] = f
    }

    func toggleFav(_ f: Food) {
        if data.foods[f.id] == nil && f.source != "basis" { saveFood(f) }
        if data.favFoods.contains(f.id) {
            data.favFoods.removeAll { $0 == f.id }
        } else {
            data.favFoods.insert(f.id, at: 0)
        }
    }

    private func touchRecent(_ id: String) {
        data.recentFoods = [id] + data.recentFoods.filter { $0 != id }.prefix(39)
    }

    static func nutrients(_ food: Food, grams: Double) -> Nutri {
        let k = grams / 100
        return Nutri(kcal: (food.per100.kcal * k).rounded(), p: round1(food.per100.p * k), c: round1(food.per100.c * k), f: round1(food.per100.f * k))
    }

    func entries(_ date: String) -> [FoodEntry] {
        data.foodLog.filter { $0.date == date }
    }

    static func sum(_ list: [FoodEntry]) -> Nutri {
        var n = Nutri()
        for e in list {
            n.kcal += e.kcal
            n.p += e.p
            n.c += e.c
            n.f += e.f
        }
        n.kcal = n.kcal.rounded()
        n.count = list.count
        return n
    }

    func totals(_ date: String) -> Nutri { Store.sum(entries(date)) }

    func addEntry(food: Food, grams: Double, meal: Meal, date: String) {
        if food.source == "off" && data.foods[food.id] == nil { saveFood(food) } // bewaren voor offline gebruik
        let n = Store.nutrients(food, grams: grams)
        data.foodLog.append(FoodEntry(date: date, meal: meal.rawValue, foodId: food.id, name: food.name, brand: food.brand,
                                      grams: round1(grams), kcal: n.kcal, p: n.p, c: n.c, f: n.f))
        touchRecent(food.id)
    }

    func updateEntry(_ id: String, food: Food, grams: Double, meal: Meal) {
        guard let i = data.foodLog.firstIndex(where: { $0.id == id }) else { return }
        let n = Store.nutrients(food, grams: grams)
        data.foodLog[i].grams = round1(grams)
        data.foodLog[i].meal = meal.rawValue
        data.foodLog[i].kcal = n.kcal
        data.foodLog[i].p = n.p
        data.foodLog[i].c = n.c
        data.foodLog[i].f = n.f
    }

    func saveQuick(id: String?, name: String, kcal: Double, p: Double, c: Double, f: Double, meal: Meal, date: String) {
        if let id = id, let i = data.foodLog.firstIndex(where: { $0.id == id }) {
            data.foodLog[i].name = name
            data.foodLog[i].kcal = kcal.rounded()
            data.foodLog[i].p = round1(p)
            data.foodLog[i].c = round1(c)
            data.foodLog[i].f = round1(f)
            data.foodLog[i].meal = meal.rawValue
        } else {
            data.foodLog.append(FoodEntry(date: date, meal: meal.rawValue, name: name, kcal: kcal.rounded(), p: round1(p), c: round1(c), f: round1(f)))
        }
    }

    func deleteEntry(_ id: String) {
        data.foodLog.removeAll { $0.id == id }
    }

    func copyMeal(_ meal: Meal, from: String, to: String) {
        let source = entries(from).filter { $0.meal == meal.rawValue }
        for var e in source {
            e.id = UUID().uuidString
            e.date = to
            e.ts = Store.nowMs()
            data.foodLog.append(e)
        }
    }

    func water(_ date: String) -> Double { data.water[date] ?? 0 }

    func addWater(_ date: String, _ ml: Double) {
        data.water[date] = max(0, water(date) + ml)
    }

    // MARK: - Lichaam

    var sortedWeights: [WeightEntry] { data.weights.sorted { $0.date < $1.date } }

    var currentWeight: Double { sortedWeights.last?.kg ?? data.profile.weightKg }

    func setWeight(_ date: String, _ kg: Double?) {
        data.weights.removeAll { $0.date == date }
        if let kg = kg {
            data.weights.append(WeightEntry(date: date, kg: round1(kg)))
            data.profile.weightKg = round1(kg)
        }
        recalcTargets()
    }

    func saveMeasurement(_ m: BodyMeasurement) {
        if let i = data.measurements.firstIndex(where: { $0.date == m.date }) {
            var merged = data.measurements[i]
            for def in Library.measures where m[def.key] != nil { merged[def.key] = m[def.key] }
            data.measurements[i] = merged
        } else {
            data.measurements.append(m)
        }
    }

    /// Trendgewicht: exponentieel gemiddelde (10 % per dag), filtert schommelingen door vocht/zout weg.
    static func trend(_ weights: [WeightEntry]) -> [WeightEntry] {
        var out: [WeightEntry] = []
        var prevDate: String? = nil
        var prevValue: Double = 0
        for w in weights {
            guard let pd = prevDate else {
                out.append(w)
                prevDate = w.date
                prevValue = w.kg
                continue
            }
            let gap = max(1, Day.between(pd, w.date))
            let alpha = 1 - pow(0.9, Double(gap))
            prevValue += alpha * (w.kg - prevValue)
            prevDate = w.date
            out.append(WeightEntry(date: w.date, kg: (prevValue * 100).rounded() / 100))
        }
        return out
    }

    func recalcTargets() {
        guard data.profile.autoTargets else { return }
        data.profile.targets = Nutrition.targets(data.profile, weight: currentWeight)
    }

    // MARK: - Statistieken

    /// Dagen op rij met iets gelogd (vandaag telt mee zodra je iets logt).
    var streak: Int {
        var days = Set(data.foodLog.map { $0.date })
        days.formUnion(data.workouts.map { $0.date })
        days.formUnion(data.weights.map { $0.date })
        var key = Day.today
        if !days.contains(key) { key = Day.add(key, days: -1) }
        var n = 0
        while days.contains(key) {
            n += 1
            key = Day.add(key, days: -1)
        }
        return n
    }

    /// Eerste datum met gegevens (voor de periode "Alles").
    var firstDataDate: String {
        let dates = data.foodLog.map { $0.date } + data.workouts.map { $0.date } + data.weights.map { $0.date }
        return dates.min() ?? Day.add(Day.today, days: -30)
    }
}

// MARK: - Maaltijden

enum Meal: String, CaseIterable, Identifiable {
    case ontbijt, lunch, diner, snack

    var id: String { rawValue }

    var label: String {
        switch self {
        case .ontbijt: return "Ontbijt"
        case .lunch: return "Lunch"
        case .diner: return "Avondeten"
        case .snack: return "Tussendoor"
        }
    }

    var symbol: String {
        switch self {
        case .ontbijt: return "sunrise.fill"
        case .lunch: return "sun.max.fill"
        case .diner: return "moon.fill"
        case .snack: return "carrot.fill"
        }
    }

    static var current: Meal {
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        let h = Double(c.hour ?? 12) + Double(c.minute ?? 0) / 60
        if h < 10.5 { return .ontbijt }
        if h < 14.5 { return .lunch }
        if h >= 17 && h < 21 { return .diner }
        return .snack
    }
}

/// Korte omschrijving van een set, bijv. "80 × 8" of "30 min · 5 km".
func describeSet(_ s: WorkoutSet, _ type: ExerciseType) -> String {
    switch type {
    case .weight:
        return "\(Fmt.kg(s.kg ?? 0)) × \(Fmt.num(s.reps ?? 0))"
    case .reps:
        if let kg = s.kg, kg > 0 { return "+\(Fmt.kg(kg)) × \(Fmt.num(s.reps ?? 0))" }
        return "\(Fmt.num(s.reps ?? 0)) reps"
    case .time:
        return "\(Fmt.num(s.seconds ?? 0)) s"
    case .cardio:
        var parts: [String] = []
        if let m = s.minutes, m > 0 { parts.append("\(Fmt.num(m, 1)) min") }
        if let km = s.km, km > 0 { parts.append("\(Fmt.num(km, 1)) km") }
        return parts.isEmpty ? "–" : parts.joined(separator: " · ")
    }
}
