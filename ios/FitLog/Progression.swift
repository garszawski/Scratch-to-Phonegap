import Foundation

// MARK: - Niveau-systeem (dubbele progressie)
//
// Elke oefening heeft een herhalingsbereik (bijv. 8–12).
// - Haal je bij ALLE werksets de bovenkant van het bereik → niveau gehaald: volgende keer zwaarder,
//   en je begint weer onderaan het bereik.
// - Lukt dat niet → zelfde gewicht, probeer 1 herhaling meer.
// - 3 trainingen vast op hetzelfde gewicht zonder vooruitgang → ±10 % lichter en opnieuw opbouwen.
// Stapgrootte: +5 kg bij zware beenoefeningen, +2 kg bij dumbbells, anders +2,5 kg.
// Bij oefeningen uit een schema (bijv. 3 × 8) is het doel precies dat aantal herhalingen.

struct Progression {
    let low: Double       // onderkant van het bereik
    let high: Double      // doel: dit bij elke set halen = niveau omhoog
    let increment: Double // kg erbij (of seconden bij tijd-oefeningen)
}

enum AdviceKind {
    case start, keepGoing, levelUp, deload
}

struct Advice {
    let kind: AdviceKind
    var kg: Double? = nil
    var reps: Double? = nil
    var seconds: Double? = nil
    let title: String
    let detail: String
}

struct LevelUp: Hashable {
    let exId: String
    let text: String
}

enum ProgressionRules {
    /// Zware basisoefeningen: lager bereik (6–10).
    static let heavyCompounds: Set<String> = [
        "squat", "front-squat", "deadlift", "bench", "incline-bench", "ohp", "bb-row", "rdl", "hip-thrust", "leg-press",
    ]
    /// Kleine spieren / isolatie: hoger bereik (10–15).
    static let isolation: Set<String> = [
        "lateral-raise", "rear-delt", "face-pull", "db-curl", "bb-curl", "hammer-curl", "pushdown", "oh-ext",
        "skullcrusher", "leg-ext", "leg-curl", "calf-raise", "db-fly", "cable-fly",
    ]
    /// Zware beenoefeningen: +5 kg per stap.
    static let lowerBody: Set<String> = ["squat", "front-squat", "deadlift", "rdl", "hip-thrust", "leg-press"]
    /// Dumbbells: +2 kg per stap (de gangbare stap in de meeste sportscholen).
    static let dumbbells: Set<String> = [
        "db-bench", "db-fly", "db-row", "db-shoulder", "db-curl", "lateral-raise", "hammer-curl",
        "goblet-squat", "lunge", "split-squat", "rear-delt",
    ]
    /// Lichaamsgewicht-oefeningen met veel herhalingen.
    static let highRepBodyweight: Set<String> = ["pushup", "crunch", "back-ext", "glute-bridge", "russian-twist"]

    static func rule(for ex: Exercise, target: Double?) -> Progression? {
        if ex.mobility == true { return nil }
        switch ex.type {
        case .weight:
            let step: Double = lowerBody.contains(ex.id) ? 5 : (dumbbells.contains(ex.id) ? 2 : 2.5)
            if let t = target, t > 0 { return Progression(low: t, high: t, increment: step) }
            if heavyCompounds.contains(ex.id) { return Progression(low: 6, high: 10, increment: step) }
            if isolation.contains(ex.id) { return Progression(low: 10, high: 15, increment: step) }
            return Progression(low: 8, high: 12, increment: step)
        case .reps:
            let high = (target ?? 0) > 0 ? target! : (highRepBodyweight.contains(ex.id) ? 20 : 12)
            return Progression(low: max(1, (high * 0.66).rounded()), high: high, increment: 2.5)
        case .time:
            let high = (target ?? 0) > 0 ? target! : 60
            return Progression(low: high, high: high, increment: 10)
        case .cardio:
            return nil
        }
    }

    static func round(_ value: Double, step: Double) -> Double {
        guard step > 0 else { return value }
        return (value / step).rounded() * step
    }
}

extension Store {
    func rule(for ex: WorkoutExercise) -> Progression? {
        ProgressionRules.rule(for: exercise(ex.exId), target: ex.target)
    }

    /// Eerdere trainingen met deze oefening (alleen werksets), nieuwste eerst.
    func sessions(_ exId: String, before: Double, limit: Int = 3) -> [[WorkoutSet]] {
        var out: [[WorkoutSet]] = []
        for w in data.workouts.sorted(by: { $0.start > $1.start }) where w.start < before {
            let sets = w.exercises
                .filter { $0.exId == exId }
                .flatMap { $0.sets.filter { $0.done && !$0.warmup } }
            if !sets.isEmpty {
                out.append(sets)
                if out.count >= limit { break }
            }
        }
        return out
    }

    /// Is het niveau gehaald met deze sets? Geeft van → naar (kg of seconden).
    func levelReached(_ sets: [WorkoutSet], type: ExerciseType, rule: Progression) -> (from: Double, to: Double)? {
        let working = sets.filter { $0.done && !$0.warmup }
        guard !working.isEmpty else { return nil }
        switch type {
        case .weight, .reps:
            let top = working.map { $0.kg ?? 0 }.max() ?? 0
            if type == .weight && top <= 0 { return nil }
            let atTop = working.filter { ($0.kg ?? 0) == top }
            guard atTop.allSatisfy({ ($0.reps ?? 0) >= rule.high }) else { return nil }
            return (top, top + rule.increment)
        case .time:
            let secs = working.map { $0.seconds ?? 0 }
            guard let lowest = secs.min(), let longest = secs.max(), lowest >= rule.high else { return nil }
            return (longest, longest + rule.increment)
        case .cardio:
            return nil
        }
    }

    /// Advies voor deze oefening op basis van de vorige trainingen.
    func advice(for ex: WorkoutExercise, start: Double) -> Advice? {
        let info = exercise(ex.exId)
        guard let rule = self.rule(for: ex) else { return nil }
        let history = sessions(ex.exId, before: start, limit: 3)
        let range = rule.low == rule.high ? Fmt.num(rule.high) : "\(Fmt.num(rule.low))–\(Fmt.num(rule.high))"

        guard let last = history.first else {
            if info.type == .time {
                return Advice(kind: .start, seconds: rule.high,
                              title: "Doel: \(Fmt.num(rule.high)) sec per set",
                              detail: "Hou je dat bij elke set vol, dan gaat je niveau omhoog.")
            }
            return Advice(kind: .start, reps: rule.low,
                          title: "Doel: \(range) herhalingen per set",
                          detail: "Kies een gewicht waarmee dat net lukt. Haal je bij elke set \(Fmt.num(rule.high)), dan gaat het gewicht omhoog.")
        }

        if let up = levelReached(last, type: info.type, rule: rule) {
            switch info.type {
            case .time:
                return Advice(kind: .levelUp, seconds: up.to,
                              title: "Niveau omhoog: \(Fmt.num(up.to)) sec",
                              detail: "Vorige keer hield je elke set minstens \(Fmt.num(rule.high)) sec vol.")
            case .reps:
                return Advice(kind: .levelUp, kg: up.to, reps: rule.low,
                              title: "Niveau omhoog: \(Fmt.kg(up.to)) kg extra",
                              detail: "Vorige keer haalde je bij elke set \(Fmt.num(rule.high)) herhalingen. Gebruik een dipriem of gewichtsvest, of kies een zwaardere variant.")
            default:
                let next = rule.low == rule.high
                    ? "Doe weer \(Fmt.num(rule.high)) herhalingen per set."
                    : "Begin nu weer bij \(Fmt.num(rule.low))."
                return Advice(kind: .levelUp, kg: up.to, reps: rule.low,
                              title: "Niveau omhoog: \(Fmt.kg(up.to)) kg (+\(Fmt.kg(rule.increment)))",
                              detail: "Vorige keer haalde je bij elke set \(Fmt.num(rule.high)) herhalingen op \(Fmt.kg(up.from)) kg. " + next)
            }
        }

        // Vastgelopen: 3 trainingen hetzelfde topgewicht en niet meer herhalingen dan de eerste keer.
        if info.type == .weight, history.count >= 3 {
            let tops = history.map { s in s.map { $0.kg ?? 0 }.max() ?? 0 }
            let totals = history.map { s in s.reduce(0) { $0 + ($1.reps ?? 0) } }
            if let top = tops.first, top > 0, tops.allSatisfy({ $0 == top }), totals[0] <= totals[2] {
                let lighter = max(rule.increment, ProgressionRules.round(top * 0.9, step: rule.increment))
                return Advice(kind: .deload, kg: lighter, reps: rule.low,
                              title: "Even terugschakelen: \(Fmt.kg(lighter)) kg",
                              detail: "Je zit al 3 trainingen vast op \(Fmt.kg(top)) kg. Ga ±10 % lichter en bouw opnieuw op, dan kom je er sterker voorbij.")
            }
        }

        let top = last.map { $0.kg ?? 0 }.max() ?? 0
        switch info.type {
        case .time:
            return Advice(kind: .keepGoing,
                          title: "Doel: \(Fmt.num(rule.high)) sec per set",
                          detail: "Hou je dat bij elke set vol, dan gaat je niveau omhoog (+\(Fmt.num(rule.increment)) sec).")
        case .reps:
            return Advice(kind: .keepGoing,
                          title: "Doel: \(range) herhalingen per set",
                          detail: "Haal je bij elke set \(Fmt.num(rule.high)), dan mag er gewicht bij.")
        default:
            return Advice(kind: .keepGoing,
                          title: "Doel: \(range) herhalingen op \(Fmt.kg(top)) kg",
                          detail: "Probeer 1 herhaling meer dan vorige keer. Haal je bij elke set \(Fmt.num(rule.high)), dan gaat het gewicht omhoog (+\(Fmt.kg(rule.increment)) kg).")
        }
    }

    /// Melding tijdens de training zodra je het niveau haalt (alle werksets afgevinkt en op doel).
    func liveLevelMessage(for ex: WorkoutExercise) -> String? {
        let info = exercise(ex.exId)
        guard let rule = self.rule(for: ex) else { return nil }
        let working = ex.sets.filter { !$0.warmup }
        guard !working.isEmpty, working.allSatisfy({ $0.done }),
              let up = levelReached(working, type: info.type, rule: rule) else { return nil }
        switch info.type {
        case .time: return "Niveau gehaald! Volgende keer \(Fmt.num(up.to)) sec."
        case .reps: return "Niveau gehaald! Volgende keer \(Fmt.kg(up.to)) kg extra."
        default: return "Niveau gehaald! Volgende keer \(Fmt.kg(up.to)) kg bij \(info.name)."
        }
    }

    /// Oefeningen waarbij je in deze training het niveau haalde.
    func levelUps(_ w: Workout) -> [LevelUp] {
        w.exercises.compactMap { e -> LevelUp? in
            let info = exercise(e.exId)
            guard let rule = ProgressionRules.rule(for: info, target: e.target),
                  let up = levelReached(e.sets, type: info.type, rule: rule) else { return nil }
            switch info.type {
            case .time: return LevelUp(exId: e.exId, text: "\(Fmt.num(up.from)) → \(Fmt.num(up.to)) sec")
            case .reps: return LevelUp(exId: e.exId, text: "+\(Fmt.kg(up.to)) kg extra")
            default: return LevelUp(exId: e.exId, text: "\(Fmt.kg(up.from)) → \(Fmt.kg(up.to)) kg")
            }
        }
    }
}
