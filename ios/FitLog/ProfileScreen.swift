import SwiftUI
import UniformTypeIdentifiers

struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct ProfileScreen: View {
    @EnvironmentObject var store: Store
    @State private var exporting = false
    @State private var importing = false
    @State private var exportDocument: BackupDocument? = nil
    @State private var confirmReset = false
    @State private var alertText: String? = nil

    private var profile: Profile { store.data.profile }

    /// Binding naar een profielveld; herberekent daarna de doelen.
    private func field<T>(_ key: WritableKeyPath<Profile, T>) -> Binding<T> {
        Binding(
            get: { store.data.profile[keyPath: key] },
            set: { value in
                store.data.profile[keyPath: key] = value
                store.recalcTargets()
            }
        )
    }

    private func target(_ key: WritableKeyPath<Targets, Double>) -> Binding<Double?> {
        Binding(
            get: { store.data.profile.targets[keyPath: key] },
            set: { value in
                if let v = value, v >= 0 { store.data.profile.targets[keyPath: key] = v.rounded() }
            }
        )
    }

    private var birthYear: Binding<Double?> {
        Binding(
            get: { Double(store.data.profile.birthYear) },
            set: { value in
                let year = Calendar.current.component(.year, from: Date())
                if let v = value, v >= 1920, v <= Double(year - 12) {
                    store.data.profile.birthYear = Int(v)
                    store.recalcTargets()
                }
            }
        )
    }

    private var height: Binding<Double?> {
        Binding(
            get: { store.data.profile.heightCm },
            set: { value in
                if let v = value, v >= 120, v <= 230 {
                    store.data.profile.heightCm = v
                    store.recalcTargets()
                }
            }
        )
    }

    private var weight: Binding<Double?> {
        Binding(
            get: { store.currentWeight },
            set: { value in
                if let v = value, v > 20, v < 400 { store.setWeight(Day.today, v) }
            }
        )
    }

    private var goalWeight: Binding<Double?> {
        Binding(
            get: { store.data.profile.goalWeightKg },
            set: { value in
                if let v = value, v > 20, v < 400 {
                    store.data.profile.goalWeightKg = v
                } else if value == nil {
                    store.data.profile.goalWeightKg = nil
                }
            }
        )
    }

    private var targetsFooter: String {
        let t = profile.targets
        if profile.autoTargets {
            let protein = profile.goal.hasPrefix("lose") ? "2,0" : "1,6"
            return "Mifflin-St Jeor × activiteit. Eiwit: \(protein) g per kg. Vet: 27 % van je calorieën. Dit is een schatting: kijk na 2–3 weken naar je gewichtstrend en pas zo nodig aan."
        }
        return "Macro's tellen op tot \(Fmt.num(t.p * 4 + t.c * 4 + t.f * 9)) kcal."
    }

    var body: some View {
        let calc = Nutrition.targets(profile, weight: store.currentWeight)
        let targets = profile.targets

        NavigationStack {
            Form {
                Section("Over jou") {
                    TextField("Naam (optioneel)", text: $store.data.profile.name)
                    Picker("Geslacht", selection: field(\.sex)) {
                        Text("Man").tag("m")
                        Text("Vrouw").tag("v")
                    }
                    .pickerStyle(.segmented)
                    numberRow("Geboortejaar", "", birthYear, decimal: false)
                    numberRow("Lengte", "cm", height, decimal: false)
                    numberRow("Gewicht nu", "kg", weight)
                    numberRow("Streefgewicht", "kg", goalWeight)
                    LabeledContent("BMI", value: Fmt.num(Nutrition.bmi(weight: store.currentWeight, heightCm: profile.heightCm), 1))
                }
                .listRowBackground(Theme.card)

                Section {
                    Picker("Doel", selection: field(\.goal)) {
                        ForEach(Nutrition.goals) { g in Text(g.label).tag(g.value) }
                    }
                    Picker("Activiteit", selection: field(\.activity)) {
                        ForEach(Nutrition.activityLevels) { a in Text(a.label).tag(a.value) }
                    }
                    Stepper("Trainingen per week: \(profile.weeklyWorkouts)", value: field(\.weeklyWorkouts), in: 1...14)
                    Stepper("Rusttijd: \(profile.restSec) sec", value: field(\.restSec), in: 0...600, step: 15)
                } header: {
                    Text("Doel & activiteit")
                } footer: {
                    Text(Nutrition.activityLevels.first(where: { $0.value == profile.activity })?.hint ?? "")
                }
                .listRowBackground(Theme.card)

                Section {
                    Toggle("Automatisch berekenen", isOn: field(\.autoTargets))
                    if profile.autoTargets {
                        LabeledContent("Ruststofwisseling", value: "\(Fmt.num(Nutrition.bmr(profile, weight: store.currentWeight))) kcal")
                        LabeledContent("Verbruik per dag", value: "\(Fmt.num(Nutrition.tdee(profile, weight: store.currentWeight))) kcal")
                        LabeledContent("Calorie-doel", value: "\(Fmt.num(calc.kcal)) kcal")
                        LabeledContent("Eiwit", value: "\(Fmt.num(targets.p)) g")
                        LabeledContent("Koolhydraten", value: "\(Fmt.num(targets.c)) g")
                        LabeledContent("Vet", value: "\(Fmt.num(targets.f)) g")
                        LabeledContent("Water", value: "\(Fmt.num(targets.waterMl)) ml")
                    } else {
                        numberRow("Calorieën", "kcal", target(\.kcal), decimal: false)
                        numberRow("Eiwit", "g", target(\.p), decimal: false)
                        numberRow("Koolhydraten", "g", target(\.c), decimal: false)
                        numberRow("Vet", "g", target(\.f), decimal: false)
                        numberRow("Water", "ml", target(\.waterMl), decimal: false)
                    }
                } header: {
                    Text("Dagelijkse doelen")
                } footer: {
                    Text(targetsFooter)
                }
                .listRowBackground(Theme.card)

                Section {
                    Button {
                        exportDocument = BackupDocument(data: store.exportData())
                        exporting = true
                    } label: {
                        Label("Back-up exporteren", systemImage: "square.and.arrow.up")
                    }
                    .fileExporter(isPresented: $exporting, document: exportDocument, contentType: .json, defaultFilename: "fitlog-backup-\(Day.today)") { result in
                        if case .failure(let error) = result { alertText = error.localizedDescription }
                    }

                    Button {
                        importing = true
                    } label: {
                        Label("Back-up importeren", systemImage: "square.and.arrow.down")
                    }
                    .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                        importBackup(result)
                    }
                } header: {
                    Text("Back-up")
                } footer: {
                    Text("Je gegevens staan alleen op deze iPhone. Bewaar af en toe een back-up in Bestanden of iCloud Drive, zeker voordat je de app verwijdert of opnieuw installeert. Back-ups van de FitLog-webapp kun je hier ook importeren.")
                }
                .listRowBackground(Theme.card)

                Section {
                    Button("Alle gegevens wissen", role: .destructive) { confirmReset = true }
                } footer: {
                    Text("Productdata: Open Food Facts (ODbL). Barcode scannen: Apple VisionKit. FitLog geeft algemene richtlijnen en is geen medisch advies.")
                }
                .listRowBackground(Theme.card)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle("Profiel")
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Gereed") { hideKeyboard() }
                }
            }
            .confirmationDialog("Alle trainingen, voeding en metingen wissen?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Alles wissen", role: .destructive) { store.resetAll() }
                Button("Annuleer", role: .cancel) {}
            }
            .alert("FitLog", isPresented: Binding(get: { alertText != nil }, set: { if !$0 { alertText = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(alertText ?? "")
            }
            .safeAreaInset(edge: .bottom) { WorkoutBar() }
        }
    }

    private func numberRow(_ label: String, _ unit: String, _ value: Binding<Double?>, decimal: Bool = true) -> some View {
        HStack {
            Text(label)
            Spacer()
            NumberField(value: value, placeholder: "–", decimal: decimal, alignment: .trailing)
                .frame(width: 100)
            if !unit.isEmpty {
                Text(unit).foregroundStyle(Theme.text2).frame(width: 34, alignment: .leading)
            }
        }
    }

    private func importBackup(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            do {
                let raw = try Data(contentsOf: url)
                try store.importData(raw)
                alertText = "Back-up geïmporteerd."
            } catch {
                alertText = error.localizedDescription
            }
        case .failure(let error):
            alertText = error.localizedDescription
        }
    }
}

// MARK: - Eerste keer openen

struct OnboardingView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var sex = "m"
    @State private var birthYear: Double? = 1995
    @State private var height: Double? = 178
    @State private var weight: Double? = 78
    @State private var weekly = 3
    @State private var goal = "maintain"
    @State private var activity = 1.55

    private var valid: Bool {
        let year = Calendar.current.component(.year, from: Date())
        guard let y = birthYear, let h = height, let w = weight else { return false }
        return y >= 1920 && y <= Double(year - 12) && h >= 120 && h <= 230 && w > 20 && w < 400
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Image(systemName: "dumbbell.fill")
                            .font(.system(size: 34))
                            .foregroundStyle(Color.white)
                            .frame(width: 64, height: 64)
                            .background(Theme.red, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        Text("Welkom bij FitLog").font(.title2.weight(.bold))
                        Text("Vul een paar gegevens in, dan berekent FitLog je calorie- en eiwitdoel. Alles blijft op je iPhone.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.text2)
                    }
                    .padding(.vertical, 6)
                }
                .listRowBackground(Color.clear)

                Section("Over jou") {
                    Picker("Geslacht", selection: $sex) {
                        Text("Man").tag("m")
                        Text("Vrouw").tag("v")
                    }
                    .pickerStyle(.segmented)
                    row("Geboortejaar", "", $birthYear, decimal: false)
                    row("Lengte", "cm", $height, decimal: false)
                    row("Gewicht", "kg", $weight, decimal: true)
                }
                .listRowBackground(Theme.card)

                Section("Doel") {
                    Picker("Wat wil je?", selection: $goal) {
                        ForEach(Nutrition.goals) { g in Text(g.label).tag(g.value) }
                    }
                    Picker("Hoe actief ben je?", selection: $activity) {
                        ForEach(Nutrition.activityLevels) { a in Text(a.label).tag(a.value) }
                    }
                    Stepper("Trainingen per week: \(weekly)", value: $weekly, in: 1...14)
                }
                .listRowBackground(Theme.card)

                Section {
                    Button("Bereken mijn doelen") { save() }
                        .buttonStyle(.primary)
                        .disabled(!valid)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Later") {
                        store.data.profile.onboarded = true
                        dismiss()
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Gereed") { hideKeyboard() }
                }
            }
        }
    }

    private func row(_ label: String, _ unit: String, _ value: Binding<Double?>, decimal: Bool) -> some View {
        HStack {
            Text(label)
            Spacer()
            NumberField(value: value, placeholder: "–", decimal: decimal, alignment: .trailing)
                .frame(width: 100)
            if !unit.isEmpty {
                Text(unit).foregroundStyle(Theme.text2).frame(width: 30, alignment: .leading)
            }
        }
    }

    private func save() {
        guard valid, let y = birthYear, let h = height, let w = weight else { return }
        store.data.profile.sex = sex
        store.data.profile.birthYear = Int(y)
        store.data.profile.heightCm = h
        store.data.profile.goal = goal
        store.data.profile.activity = activity
        store.data.profile.weeklyWorkouts = weekly
        store.data.profile.autoTargets = true
        store.data.profile.onboarded = true
        store.setWeight(Day.today, w)
        store.recalcTargets()
        dismiss()
    }
}
