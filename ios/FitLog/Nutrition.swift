import Foundation

// Calorie- en macrodoelen.
// - Ruststofwisseling (BMR): Mifflin-St Jeor.
// - Verbruik (TDEE) = BMR × activiteitsfactor.
// - Afvallen ≈ −550 kcal/dag (~0,5 kg/week), rustig afvallen −275, spieropbouw +250.
// - Eiwit 1,6 g/kg (Morton e.a. 2018), bij afvallen 2,0 g/kg. Vet 27 % van de kcal, rest koolhydraten.

struct ActivityLevel: Identifiable, Hashable {
    let value: Double
    let label: String
    let hint: String
    var id: Double { value }
}

struct GoalOption: Identifiable, Hashable {
    let value: String
    let label: String
    let hint: String
    let delta: Double
    let proteinPerKg: Double
    var id: String { value }
}

enum Nutrition {
    static let activityLevels: [ActivityLevel] = [
        ActivityLevel(value: 1.2, label: "Zittend", hint: "Kantoorwerk, weinig beweging"),
        ActivityLevel(value: 1.375, label: "Licht actief", hint: "1–3× per week sporten"),
        ActivityLevel(value: 1.55, label: "Gemiddeld actief", hint: "3–5× per week sporten"),
        ActivityLevel(value: 1.725, label: "Zeer actief", hint: "6–7× per week sporten"),
        ActivityLevel(value: 1.9, label: "Extreem actief", hint: "Zwaar fysiek werk + sporten"),
    ]

    static let goals: [GoalOption] = [
        GoalOption(value: "lose", label: "Afvallen", hint: "≈ 0,5 kg per week", delta: -550, proteinPerKg: 2.0),
        GoalOption(value: "lose-slow", label: "Rustig afvallen", hint: "≈ 0,25 kg per week", delta: -275, proteinPerKg: 2.0),
        GoalOption(value: "maintain", label: "Op gewicht blijven", hint: "Fit worden, gewicht gelijk", delta: 0, proteinPerKg: 1.6),
        GoalOption(value: "gain", label: "Spiermassa opbouwen", hint: "Licht overschot", delta: 250, proteinPerKg: 1.6),
    ]

    static func goalLabel(_ value: String) -> String {
        goals.first { $0.value == value }?.label ?? value
    }

    static func age(_ p: Profile) -> Int {
        max(14, Calendar.current.component(.year, from: Date()) - p.birthYear)
    }

    static func bmr(_ p: Profile, weight: Double) -> Double {
        let base = 10 * weight + 6.25 * p.heightCm - 5 * Double(age(p))
        return p.sex == "v" ? base - 161 : base + 5
    }

    static func tdee(_ p: Profile, weight: Double) -> Double {
        bmr(p, weight: weight) * p.activity
    }

    static func targets(_ p: Profile, weight: Double) -> Targets {
        let goal = goals.first { $0.value == p.goal } ?? goals[2]
        let floor: Double = p.sex == "v" ? 1200 : 1500
        let kcal = (max(floor, tdee(p, weight: weight) + goal.delta) / 10).rounded() * 10
        let protein = (weight * goal.proteinPerKg).rounded()
        let fat = (kcal * 0.27 / 9).rounded()
        let carbs = max(0, ((kcal - protein * 4 - fat * 9) / 4).rounded())
        let water = min(4000, max(1500, (weight * 35 / 250).rounded() * 250))
        return Targets(kcal: kcal, p: protein, c: carbs, f: fat, waterMl: water)
    }

    static func bmi(weight: Double, heightCm: Double) -> Double {
        let m = heightCm / 100
        return m > 0 ? weight / (m * m) : 0
    }
}
