import Foundation

struct MeasureDef: Identifiable, Hashable {
    let key: String
    let label: String
    let unit: String
    var id: String { key }
}

/// Vaste inhoud: oefeningen, standaardschema's en basisproducten.
enum Library {
    static let muscles = ["Borst", "Rug", "Schouders", "Biceps", "Triceps", "Benen", "Billen", "Buik", "Cardio", "Mobiliteit"]

    static func symbol(forMuscle muscle: String) -> String {
        switch muscle {
        case "Cardio": return "figure.run"
        case "Mobiliteit": return "figure.flexibility"
        case "Buik": return "figure.core.training"
        case "Benen", "Billen": return "figure.strengthtraining.functional"
        default: return "dumbbell.fill"
        }
    }

    private static func ex(_ id: String, _ name: String, _ muscle: String, _ type: ExerciseType) -> Exercise {
        Exercise(id: id, name: name, muscle: muscle, type: type)
    }

    static let exercises: [Exercise] = [
        ex("bench", "Bankdrukken (barbell)", "Borst", .weight),
        ex("db-bench", "Bankdrukken (dumbbells)", "Borst", .weight),
        ex("incline-bench", "Schuin bankdrukken", "Borst", .weight),
        ex("db-fly", "Dumbbell flyes", "Borst", .weight),
        ex("chest-press", "Chest press (machine)", "Borst", .weight),
        ex("cable-fly", "Cable crossover", "Borst", .weight),
        ex("pushup", "Push-ups", "Borst", .reps),

        ex("deadlift", "Deadlift", "Rug", .weight),
        ex("pullup", "Optrekken (pull-ups)", "Rug", .reps),
        ex("chinup", "Chin-ups", "Rug", .reps),
        ex("lat-pulldown", "Lat pulldown", "Rug", .weight),
        ex("bb-row", "Roeien met barbell", "Rug", .weight),
        ex("db-row", "Roeien met dumbbell", "Rug", .weight),
        ex("cable-row", "Seated cable row", "Rug", .weight),
        ex("back-ext", "Back extension", "Rug", .reps),

        ex("ohp", "Overhead press (barbell)", "Schouders", .weight),
        ex("db-shoulder", "Schouderdrukken (dumbbells)", "Schouders", .weight),
        ex("lateral-raise", "Zijwaarts heffen (lateral raise)", "Schouders", .weight),
        ex("face-pull", "Face pulls", "Schouders", .weight),
        ex("rear-delt", "Reverse fly", "Schouders", .weight),

        ex("db-curl", "Biceps curl (dumbbells)", "Biceps", .weight),
        ex("bb-curl", "Biceps curl (barbell)", "Biceps", .weight),
        ex("hammer-curl", "Hammer curl", "Biceps", .weight),
        ex("pushdown", "Triceps pushdown", "Triceps", .weight),
        ex("oh-ext", "Overhead triceps extension", "Triceps", .weight),
        ex("skullcrusher", "Skull crushers", "Triceps", .weight),
        ex("dips", "Dips", "Triceps", .reps),

        ex("squat", "Squat (barbell)", "Benen", .weight),
        ex("front-squat", "Front squat", "Benen", .weight),
        ex("goblet-squat", "Goblet squat", "Benen", .weight),
        ex("leg-press", "Leg press", "Benen", .weight),
        ex("lunge", "Lunges", "Benen", .weight),
        ex("split-squat", "Bulgarian split squat", "Benen", .weight),
        ex("leg-ext", "Leg extension", "Benen", .weight),
        ex("leg-curl", "Leg curl", "Benen", .weight),
        ex("rdl", "Roemeense deadlift", "Benen", .weight),
        ex("calf-raise", "Kuitheffen", "Benen", .weight),
        ex("hip-thrust", "Hip thrust", "Billen", .weight),
        ex("glute-bridge", "Glute bridge", "Billen", .reps),

        ex("plank", "Plank", "Buik", .time),
        ex("crunch", "Crunches", "Buik", .reps),
        ex("leg-raise", "Hanging leg raise", "Buik", .reps),
        ex("russian-twist", "Russian twist", "Buik", .reps),
        ex("ab-wheel", "Ab wheel rollout", "Buik", .reps),

        ex("run", "Hardlopen", "Cardio", .cardio),
        ex("bike", "Fietsen", "Cardio", .cardio),
        ex("rower", "Roeien (ergometer)", "Cardio", .cardio),
        ex("walk", "Wandelen", "Cardio", .cardio),
        ex("swim", "Zwemmen", "Cardio", .cardio),
        ex("elliptical", "Crosstrainer", "Cardio", .cardio),
        ex("jump-rope", "Touwtjespringen", "Cardio", .time),
    ] + MySchema.exercises

    private static func t(_ exId: String, _ sets: Int, _ reps: Double) -> TemplateExercise {
        TemplateExercise(exId: exId, sets: sets, reps: reps)
    }

    static let templates: [Template] = [
        Template(id: "tpl-fullbody-a", name: "Full body A", exercises: [t("squat", 3, 8), t("bench", 3, 8), t("bb-row", 3, 10), t("plank", 3, 45)]),
        Template(id: "tpl-fullbody-b", name: "Full body B", exercises: [t("deadlift", 3, 5), t("ohp", 3, 8), t("lat-pulldown", 3, 10), t("lunge", 3, 10)]),
        Template(id: "tpl-push", name: "Push", exercises: [t("bench", 4, 8), t("db-shoulder", 3, 10), t("incline-bench", 3, 10), t("lateral-raise", 3, 15), t("pushdown", 3, 12)]),
        Template(id: "tpl-pull", name: "Pull", exercises: [t("pullup", 3, 8), t("bb-row", 3, 8), t("cable-row", 3, 12), t("face-pull", 3, 15), t("db-curl", 3, 12)]),
        Template(id: "tpl-legs", name: "Legs", exercises: [t("squat", 4, 6), t("rdl", 3, 10), t("leg-press", 3, 12), t("leg-curl", 3, 12), t("calf-raise", 4, 12)]),
    ]

    // Gemiddelde voedingswaarden per 100 g (koolhydraten zonder vezels, zoals op Europese etiketten).
    private static func f(_ id: String, _ name: String, _ kcal: Double, _ p: Double, _ c: Double, _ fat: Double, _ label: String, _ g: Double) -> Food {
        Food(id: "basis:" + id, name: name, per100: Per100(kcal: kcal, p: p, c: c, f: fat), serving: Serving(label: label, g: g), source: "basis")
    }

    static let baseFoods: [Food] = [
        f("havermout", "Havermout", 375, 13, 60, 7, "1 portie", 40),
        f("muesli", "Muesli", 365, 10, 62, 6, "1 portie", 45),
        f("cornflakes", "Cornflakes", 380, 7, 84, 0.9, "1 portie", 30),
        f("volkorenbrood", "Volkorenbrood", 225, 10, 37, 3, "1 snee", 35),
        f("bruinbrood", "Bruinbrood", 235, 9.5, 40, 3, "1 snee", 35),
        f("witbrood", "Witbrood", 250, 8.5, 47, 2.5, "1 snee", 35),
        f("rijstwafel", "Rijstwafel", 380, 8, 80, 2.8, "1 stuk", 8),
        f("ei", "Ei (gekookt)", 145, 12.5, 0.7, 10, "1 ei", 55),
        f("pindakaas", "Pindakaas", 620, 25, 13, 50, "1 eetlepel", 15),
        f("jam", "Jam", 250, 0.4, 60, 0.1, "1 portie", 15),
        f("honing", "Honing", 304, 0.3, 82, 0, "1 theelepel", 7),
        f("hagelslag", "Hagelslag (puur)", 470, 5, 70, 19, "1 portie", 15),

        f("halfvolle-melk", "Halfvolle melk", 46, 3.5, 4.8, 1.5, "1 glas", 200),
        f("magere-kwark", "Magere kwark", 57, 10, 3.6, 0.2, "1 portie", 150),
        f("skyr", "Skyr naturel", 63, 11, 4, 0.2, "1 portie", 150),
        f("yoghurt", "Halfvolle yoghurt", 47, 4, 4.5, 1.5, "1 schaaltje", 150),
        f("kaas-48", "Kaas jong belegen 48+", 360, 24, 0, 29, "1 plak", 20),
        f("kaas-30", "Kaas 30+", 275, 30, 0, 17, "1 plak", 20),

        f("kipfilet-rauw", "Kipfilet (rauw)", 110, 23.5, 0, 1.5, "1 filet", 150),
        f("kipfilet-bereid", "Kipfilet (gebakken)", 160, 30, 0, 4, "1 portie", 120),
        f("gehakt-mager", "Rundergehakt mager (rauw)", 180, 20, 0, 11, "1 portie", 125),
        f("gehakt-hoh", "Half-om-half gehakt (rauw)", 240, 18, 0, 19, "1 portie", 125),
        f("zalm", "Zalm (rauw)", 205, 20, 0, 13.5, "1 moot", 125),
        f("tonijn", "Tonijn in water (uitgelekt)", 110, 25, 0, 1, "1 blikje", 120),
        f("ham", "Achterham (beleg)", 110, 19, 1, 3.5, "1 plak", 15),
        f("kipbeleg", "Kipfilet (beleg)", 100, 21, 1, 1.5, "1 plak", 15),
        f("tofu", "Tofu naturel", 120, 12.5, 1.5, 7, "1 portie", 100),
        f("kidneybonen", "Kidneybonen (uitgelekt)", 100, 7, 13, 0.5, "1 portie", 100),
        f("linzen", "Linzen (gekookt)", 105, 9, 12, 0.4, "1 portie", 100),
        f("whey", "Whey proteïne", 380, 75, 8, 6, "1 schep", 30),

        f("rijst-wit", "Witte rijst (gekookt)", 130, 2.7, 28, 0.3, "1 portie", 180),
        f("rijst-zv", "Zilvervliesrijst (gekookt)", 120, 2.7, 25, 1, "1 portie", 180),
        f("pasta", "Pasta (gekookt)", 155, 5.5, 30, 0.9, "1 portie", 200),
        f("pasta-vk", "Volkorenpasta (gekookt)", 150, 6, 29, 1.7, "1 portie", 200),
        f("aardappel", "Aardappelen (gekookt)", 85, 2, 19, 0.1, "1 portie", 200),
        f("zoete-aardappel", "Zoete aardappel (gekookt)", 80, 1.5, 18, 0.1, "1 portie", 200),
        f("friet", "Friet", 300, 3.5, 38, 15, "1 portie", 150),
        f("pizza", "Pizza margherita", 250, 10, 30, 9, "½ pizza", 175),

        f("banaan", "Banaan", 89, 1.1, 21, 0.3, "1 stuk", 120),
        f("appel", "Appel", 52, 0.3, 12, 0.2, "1 stuk", 150),
        f("sinaasappel", "Sinaasappel", 47, 0.9, 10, 0.1, "1 stuk", 130),
        f("blauwe-bessen", "Blauwe bessen", 57, 0.7, 12, 0.3, "1 bakje", 125),
        f("aardbeien", "Aardbeien", 32, 0.7, 6, 0.3, "1 portie", 150),
        f("avocado", "Avocado", 160, 2, 2, 15, "½ avocado", 70),
        f("broccoli", "Broccoli (gekookt)", 35, 2.4, 4, 0.4, "1 portie", 150),
        f("spinazie", "Spinazie", 23, 2.9, 1.4, 0.4, "1 portie", 150),
        f("tomaat", "Tomaat", 18, 0.9, 2.6, 0.2, "1 stuk", 100),
        f("komkommer", "Komkommer", 15, 0.7, 2.6, 0.1, "½ komkommer", 150),
        f("paprika", "Paprika", 31, 1, 5, 0.3, "1 stuk", 150),
        f("wortel", "Wortel", 41, 0.9, 7, 0.2, "1 portie", 100),

        f("amandelen", "Amandelen", 600, 21, 7, 52, "1 handje", 25),
        f("walnoten", "Walnoten", 680, 15, 7, 65, "1 handje", 25),
        f("olijfolie", "Olijfolie", 884, 0, 0, 100, "1 eetlepel", 13),
        f("roomboter", "Roomboter", 740, 0.6, 0.6, 82, "1 portie", 10),
        f("mayonaise", "Mayonaise", 720, 1, 1.5, 79, "1 eetlepel", 15),

        f("pure-chocolade", "Pure chocolade 70%", 580, 8, 34, 42, "2 blokjes", 20),
        f("chips", "Chips naturel", 540, 6, 50, 34, "1 handje", 25),
        f("cola", "Cola", 42, 0, 10.6, 0, "1 blikje", 330),
        f("cola-zero", "Cola zero", 0.3, 0, 0, 0, "1 blikje", 330),
        f("jus", "Sinaasappelsap", 45, 0.7, 10, 0.2, "1 glas", 200),
        f("bier", "Bier (pils)", 41, 0.4, 3, 0, "1 glas", 250),
        f("wijn", "Wijn (rood)", 85, 0.1, 2.6, 0, "1 glas", 125),
    ]

    static let measures: [MeasureDef] = [
        MeasureDef(key: "waist", label: "Taille", unit: "cm"),
        MeasureDef(key: "chest", label: "Borst", unit: "cm"),
        MeasureDef(key: "hips", label: "Heupen", unit: "cm"),
        MeasureDef(key: "arm", label: "Bovenarm", unit: "cm"),
        MeasureDef(key: "thigh", label: "Bovenbeen", unit: "cm"),
        MeasureDef(key: "bodyFat", label: "Vetpercentage", unit: "%"),
    ]
}
