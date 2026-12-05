import Foundation

/// Gilles' trainingsschema (overgenomen uit de gym-app): maandag, dinsdag, donderdag, vrijdag.
/// Wordt één keer toegevoegd aan bestaande gegevens; eigen schema's blijven staan.
enum MySchema {
    static let id = "jims1"
    static let gymDays = [1, 2, 4, 5] // 0 = zondag … 6 = zaterdag
    static let dayShort = ["Zo", "Ma", "Di", "Wo", "Do", "Vr", "Za"]

    /// Sorteervolgorde: maandag eerst, schema's zonder dag achteraan.
    static func order(_ day: Int?) -> Int {
        guard let day = day else { return 99 }
        return (day + 6) % 7
    }

    private static func m(_ id: String, _ name: String, _ type: ExerciseType) -> Exercise {
        Exercise(id: id, name: name, muscle: "Mobiliteit", type: type, mobility: true)
    }
    private static func s(_ id: String, _ name: String, _ muscle: String, _ type: ExerciseType) -> Exercise {
        Exercise(id: id, name: name, muscle: muscle, type: type)
    }

    static let exercises: [Exercise] = [
        m("band-pull-apart", "Banded pull aparts", .reps),
        m("band-shoulder-rot", "Banded shoulder rotations", .reps),
        m("shoulder-endo", "Shoulder endorotation", .reps),
        m("shoulder-exo", "Shoulder exorotation", .reps),
        m("hip-9090", "90/90 heupmobiliteit", .time),
        m("leg-swing-side", "Zijwaartse beenzwaai", .reps),
        m("leg-swing-front", "Voorwaartse beenzwaai", .reps),
        m("bw-squat", "Squats (lichaamsgewicht)", .reps),
        m("child-pose", "Child pose", .time),
        m("worlds-greatest", "World's greatest stretch", .reps),
        m("thoracic-twist", "Thoracic twist on your side", .reps),
        m("samson-stretch", "Samson stretch", .time),
        m("cobra", "Dynamic child pose – cobra", .reps),
        s("push-press", "Push press (barbell)", "Schouders", .weight),
        s("bb-row-supinated", "Bent-over row (supinated grip)", "Rug", .weight),
        s("assisted-dip", "Dips ondersteund (machine)", "Triceps", .weight),
        s("hack-squat", "Hack squat machine", "Benen", .weight),
        s("incline-side-raise", "Side raises op incline bankje (dumbbells)", "Schouders", .weight),
        s("butterfly", "Butterfly machine", "Borst", .weight),
        s("dead-bug", "Dead bug", "Buik", .reps),
        s("cable-crunch", "Kabelstation crunch", "Buik", .weight),
        s("pallof-press", "Kabelstation Pallof press", "Buik", .weight),
        s("incline-chest-machine", "Bankdrukken incline machine", "Borst", .weight),
        s("assisted-pullup", "Supported pull-up (machine)", "Rug", .weight),
        s("chest-supported-row", "Chest supported row", "Rug", .weight),
        s("ez-curl", "Bicepscurl rotated curlstang", "Biceps", .weight),
    ]

    private static func t(_ exId: String, _ sets: Int, _ reps: Double) -> TemplateExercise {
        TemplateExercise(exId: exId, sets: sets, reps: reps)
    }

    static var templates: [Template] {
        let shoulderWarmup = [t("band-pull-apart", 1, 15), t("band-shoulder-rot", 1, 10), t("shoulder-endo", 1, 12), t("shoulder-exo", 1, 12)]
        let upperCooldown = [t("child-pose", 1, 30), t("worlds-greatest", 1, 5), t("thoracic-twist", 1, 8)]
        return [
            Template(id: "jims-c1", name: "Compounds 1",
                     exercises: shoulderWarmup + [t("db-bench", 3, 10), t("pullup", 4, 10), t("push-press", 3, 8), t("bb-row-supinated", 3, 8), t("assisted-dip", 3, 10)] + upperCooldown,
                     day: 1),
            Template(id: "jims-legs", name: "Legs",
                     exercises: [t("hip-9090", 1, 30), t("leg-swing-side", 1, 10), t("leg-swing-front", 1, 10), t("bw-squat", 1, 10),
                                 t("squat", 4, 10), t("rdl", 3, 8), t("split-squat", 3, 8), t("leg-ext", 4, 10), t("leg-curl", 3, 10), t("hack-squat", 3, 15),
                                 t("samson-stretch", 1, 30), t("cobra", 1, 8)],
                     day: 2),
            Template(id: "jims-sa", name: "Shoulders & Arms",
                     exercises: shoulderWarmup + [t("push-press", 4, 10), t("db-shoulder", 3, 10), t("incline-side-raise", 3, 10), t("butterfly", 3, 10),
                                                  t("dead-bug", 3, 10), t("cable-crunch", 3, 10), t("pallof-press", 3, 10)],
                     day: 4),
            Template(id: "jims-c2", name: "Compounds 2",
                     exercises: shoulderWarmup + [t("incline-chest-machine", 3, 10), t("assisted-pullup", 4, 10), t("chest-supported-row", 3, 10),
                                                  t("assisted-dip", 3, 10), t("ez-curl", 3, 10), t("pushdown", 3, 10), t("hammer-curl", 3, 10), t("oh-ext", 3, 12)] + upperCooldown,
                     day: 5),
        ]
    }

    static func importIfNeeded(_ data: inout AppData) {
        guard !data.imports.contains(id) else { return }
        let existing = Set(data.templates.map { $0.id })
        data.templates = templates.filter { !existing.contains($0.id) } + data.templates
        if data.profile.gymDays.isEmpty { data.profile.gymDays = gymDays }
        data.imports.append(id)
    }
}
