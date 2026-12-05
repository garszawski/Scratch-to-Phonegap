import Foundation

// MARK: - Datamodel
// Hetzelfde JSON-formaat als de FitLog-webapp, zodat je een back-up van de webapp kunt importeren.
// Het decoderen is bewust "vergevingsgezind": ontbrekende of kapotte velden krijgen een standaardwaarde.

enum ExerciseType: String, Codable, CaseIterable, Identifiable {
    case weight, reps, time, cardio
    var id: String { rawValue }
    var label: String {
        switch self {
        case .weight: return "Gewicht × herhalingen"
        case .reps: return "Herhalingen (lichaamsgewicht)"
        case .time: return "Tijd"
        case .cardio: return "Cardio (tijd + afstand)"
        }
    }
}

struct Exercise: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var muscle: String
    var type: ExerciseType
    var custom: Bool? = nil
    var mobility: Bool? = nil // warming-up/cooldown: telt niet mee voor het niveau
}

struct Targets: Codable, Equatable {
    var kcal: Double = 2400
    var p: Double = 125
    var c: Double = 290
    var f: Double = 72
    var waterMl: Double = 2500
}

struct Profile: Codable {
    var name: String = ""
    var sex: String = "m" // "m" of "v"
    var birthYear: Int = 1995
    var heightCm: Double = 178
    var weightKg: Double = 78
    var activity: Double = 1.55
    var goal: String = "maintain"
    var goalWeightKg: Double? = nil
    var weeklyWorkouts: Int = 3
    var restSec: Int = 90
    var theme: String = "auto"
    var autoTargets: Bool = true
    var targets: Targets = Targets()
    var onboarded: Bool = false
    var accent: String = "red"
    var gymDays: [Int] = [] // weekdagen: 0 = zondag … 6 = zaterdag (zoals de webapp)
    var gymHour: Int = 18
    var gymMinute: Int = 0
    var gymReminders: Bool = false
    var mealReminders: Bool = false
}

struct WeightEntry: Codable, Identifiable, Hashable {
    var date: String
    var kg: Double
    var id: String { date }
}

struct BodyMeasurement: Codable, Identifiable, Hashable {
    var date: String
    var waist: Double? = nil
    var chest: Double? = nil
    var hips: Double? = nil
    var arm: Double? = nil
    var thigh: Double? = nil
    var bodyFat: Double? = nil
    var id: String { date }

    subscript(key: String) -> Double? {
        get {
            switch key {
            case "waist": return waist
            case "chest": return chest
            case "hips": return hips
            case "arm": return arm
            case "thigh": return thigh
            case "bodyFat": return bodyFat
            default: return nil
            }
        }
        set {
            switch key {
            case "waist": waist = newValue
            case "chest": chest = newValue
            case "hips": hips = newValue
            case "arm": arm = newValue
            case "thigh": thigh = newValue
            case "bodyFat": bodyFat = newValue
            default: break
            }
        }
    }
}

struct Per100: Codable, Hashable {
    var kcal: Double
    var p: Double
    var c: Double
    var f: Double
}

struct Serving: Codable, Hashable {
    var label: String
    var g: Double
}

struct Food: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var brand: String? = nil
    var barcode: String? = nil
    var emoji: String? = nil
    var image: String? = nil
    var per100: Per100
    var serving: Serving? = nil
    var source: String = "custom"
}

struct FoodEntry: Codable, Identifiable, Hashable {
    var id: String = UUID().uuidString
    var date: String
    var meal: String
    var foodId: String? = nil
    var name: String
    var brand: String? = nil
    var emoji: String? = nil
    var image: String? = nil
    var grams: Double? = nil
    var kcal: Double
    var p: Double
    var c: Double
    var f: Double
    var ts: Double = Date().timeIntervalSince1970 * 1000
}

struct WorkoutSet: Codable, Identifiable, Hashable {
    var id: String = UUID().uuidString
    var kg: Double? = nil
    var reps: Double? = nil
    var seconds: Double? = nil
    var minutes: Double? = nil
    var km: Double? = nil
    var done: Bool = false
    var warmup: Bool = false
}

struct WorkoutExercise: Codable, Identifiable, Hashable {
    var id: String = UUID().uuidString
    var exId: String
    var target: Double? = nil
    var sets: [WorkoutSet] = []
}

struct PR: Codable, Hashable {
    var exId: String
    var label: String
    var kind: String
}

struct Workout: Codable, Identifiable, Hashable {
    var id: String = UUID().uuidString
    var name: String
    var date: String
    var start: Double // milliseconden sinds 1970 (zoals in JavaScript)
    var end: Double? = nil
    var exercises: [WorkoutExercise] = []
    var note: String = ""
    var prs: [PR] = []

    var startDate: Date { Date(timeIntervalSince1970: start / 1000) }
    var durationSeconds: Double { ((end ?? Date().timeIntervalSince1970 * 1000) - start) / 1000 }
}

struct TemplateExercise: Codable, Identifiable, Hashable {
    var id: String = UUID().uuidString
    var exId: String
    var sets: Int = 3
    var reps: Double? = nil
}

struct Template: Codable, Identifiable, Hashable {
    var id: String = "tpl-" + UUID().uuidString
    var name: String
    var exercises: [TemplateExercise] = []
    var day: Int? = nil // 0 = zondag … 6 = zaterdag
}

struct ShoppingItem: Codable, Identifiable, Hashable {
    var id: String = UUID().uuidString
    var name: String
    var amount: String = ""
    var category: String = "Overig"
    var foodId: String? = nil
    var checked: Bool = false
    var smart: Bool = false // door Claude toegevoegd (wordt vervangen bij een nieuw weekmenu)
}

struct AppData: Codable {
    var version: Int = 1
    var createdAt: Double = Date().timeIntervalSince1970 * 1000
    var profile: Profile = Profile()
    var weights: [WeightEntry] = []
    var measurements: [BodyMeasurement] = []
    var foods: [String: Food] = [:]
    var recentFoods: [String] = []
    var favFoods: [String] = []
    var foodLog: [FoodEntry] = []
    var water: [String: Double] = [:]
    var workouts: [Workout] = []
    var activeWorkout: Workout? = nil
    var templates: [Template] = Library.templates
    var customExercises: [Exercise] = []
    var shopping: [ShoppingItem] = []
    var imports: [String] = []
    var mealPlan: [PlannedMeal] = []
    var mealPrep: [PrepNote] = []
}

// MARK: - Vergevingsgezind decoderen

private struct Lossy<T: Decodable>: Decodable {
    let value: T?
    init(from decoder: Decoder) throws {
        value = try? T(from: decoder)
    }
}

extension KeyedDecodingContainer {
    /// Waarde of standaardwaarde als het veld ontbreekt of ongeldig is.
    func value<T: Decodable>(_ key: Key, _ fallback: T) -> T {
        if let v = try? decodeIfPresent(T.self, forKey: key) { return v }
        return fallback
    }

    /// Optionele waarde; ongeldig telt als nil.
    func opt<T: Decodable>(_ key: Key) -> T? {
        if let v = try? decodeIfPresent(T.self, forKey: key) { return v }
        return nil
    }

    /// Geheel getal; accepteert ook kommagetallen uit JavaScript (bijv. 3.0).
    func int(_ key: Key, _ fallback: Int) -> Int {
        if let i = try? decodeIfPresent(Int.self, forKey: key) { return i }
        if let d = try? decodeIfPresent(Double.self, forKey: key), d.isFinite { return Int(d.rounded()) }
        return fallback
    }

    /// Lijst waarin kapotte elementen worden overgeslagen in plaats van alles te laten mislukken.
    func list<T: Decodable>(_ key: Key) -> [T] {
        guard let items = try? decodeIfPresent([Lossy<T>].self, forKey: key) else { return [] }
        return items.compactMap { $0.value }
    }
}

extension Targets {
    init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kcal = c.value(.kcal, kcal)
        p = c.value(.p, p)
        self.c = c.value(.c, self.c)
        f = c.value(.f, f)
        waterMl = c.value(.waterMl, waterMl)
    }
}

extension Profile {
    init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = c.value(.name, name)
        sex = c.value(.sex, sex)
        birthYear = c.int(.birthYear, birthYear)
        heightCm = c.value(.heightCm, heightCm)
        weightKg = c.value(.weightKg, weightKg)
        activity = c.value(.activity, activity)
        goal = c.value(.goal, goal)
        goalWeightKg = c.opt(.goalWeightKg)
        weeklyWorkouts = c.int(.weeklyWorkouts, weeklyWorkouts)
        restSec = c.int(.restSec, restSec)
        theme = c.value(.theme, theme)
        autoTargets = c.value(.autoTargets, autoTargets)
        targets = c.value(.targets, targets)
        onboarded = c.value(.onboarded, onboarded)
        accent = c.value(.accent, accent)
        gymDays = c.value(.gymDays, gymDays)
        gymHour = c.int(.gymHour, gymHour)
        gymMinute = c.int(.gymMinute, gymMinute)
        gymReminders = c.value(.gymReminders, gymReminders)
        mealReminders = c.value(.mealReminders, mealReminders)
    }
}

extension Per100 {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(kcal: c.value(.kcal, 0), p: c.value(.p, 0), c: c.value(.c, 0), f: c.value(.f, 0))
    }
}

extension Food {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try c.decode(String.self, forKey: .id),
            name: try c.decode(String.self, forKey: .name),
            brand: c.opt(.brand),
            barcode: c.opt(.barcode),
            emoji: c.opt(.emoji),
            image: c.opt(.image),
            per100: try c.decode(Per100.self, forKey: .per100),
            serving: c.opt(.serving),
            source: c.value(.source, "custom")
        )
    }
}

extension FoodEntry {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: c.value(.id, UUID().uuidString),
            date: try c.decode(String.self, forKey: .date),
            meal: c.value(.meal, "snack"),
            foodId: c.opt(.foodId),
            name: c.value(.name, "Onbekend"),
            brand: c.opt(.brand),
            emoji: c.opt(.emoji),
            image: c.opt(.image),
            grams: c.opt(.grams),
            kcal: c.value(.kcal, 0),
            p: c.value(.p, 0),
            c: c.value(.c, 0),
            f: c.value(.f, 0),
            ts: c.value(.ts, 0)
        )
    }
}

extension WorkoutSet {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: c.value(.id, UUID().uuidString),
            kg: c.opt(.kg),
            reps: c.opt(.reps),
            seconds: c.opt(.seconds),
            minutes: c.opt(.minutes),
            km: c.opt(.km),
            done: c.value(.done, false),
            warmup: c.value(.warmup, false)
        )
    }
}

extension WorkoutExercise {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: c.value(.id, UUID().uuidString),
            exId: try c.decode(String.self, forKey: .exId),
            target: c.opt(.target),
            sets: c.list(.sets)
        )
    }
}

extension Workout {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: c.value(.id, UUID().uuidString),
            name: c.value(.name, "Training"),
            date: try c.decode(String.self, forKey: .date),
            start: c.value(.start, 0),
            end: c.opt(.end),
            exercises: c.list(.exercises),
            note: c.value(.note, ""),
            prs: c.list(.prs)
        )
    }
}

extension TemplateExercise {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: c.value(.id, UUID().uuidString),
            exId: try c.decode(String.self, forKey: .exId),
            sets: c.int(.sets, 3),
            reps: c.opt(.reps)
        )
    }
}

extension ShoppingItem {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: c.value(.id, UUID().uuidString),
            name: try c.decode(String.self, forKey: .name),
            amount: c.value(.amount, ""),
            category: c.value(.category, "Overig"),
            foodId: c.opt(.foodId),
            checked: c.value(.checked, false),
            smart: c.value(.smart, false)
        )
    }
}

extension Template {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: c.value(.id, "tpl-" + UUID().uuidString),
            name: c.value(.name, "Schema"),
            exercises: c.list(.exercises),
            day: c.opt(.day)
        )
    }
}

extension AppData {
    init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = c.int(.version, 1)
        createdAt = c.value(.createdAt, createdAt)
        profile = c.value(.profile, Profile())
        weights = c.list(.weights)
        measurements = c.list(.measurements)
        if let dict = try? c.decodeIfPresent([String: Lossy<Food>].self, forKey: .foods) {
            foods = dict.compactMapValues { $0.value }
        }
        recentFoods = c.value(.recentFoods, [])
        favFoods = c.value(.favFoods, [])
        foodLog = c.list(.foodLog)
        water = c.value(.water, [:])
        workouts = c.list(.workouts)
        activeWorkout = c.opt(.activeWorkout)
        if c.contains(.templates) { templates = c.list(.templates) }
        customExercises = c.list(.customExercises)
        shopping = c.list(.shopping)
        imports = c.value(.imports, [])
        mealPlan = c.list(.mealPlan)
        mealPrep = c.list(.mealPrep)
    }
}
