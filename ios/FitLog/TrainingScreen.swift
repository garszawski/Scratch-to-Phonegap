import SwiftUI

struct TrainingScreen: View {
    @EnvironmentObject var store: Store
    @State private var editingTemplate: Template? = nil
    @State private var creatingTemplate = false

    private var history: [Workout] {
        store.data.workouts.sorted { $0.start > $1.start }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if store.data.activeWorkout != nil {
                        Button { store.showWorkout = true } label: {
                            Label("Ga verder met je training", systemImage: "play.fill")
                        }
                        .buttonStyle(.primary)
                    } else {
                        Button { store.startEmpty() } label: {
                            Label("Lege training starten", systemImage: "plus")
                        }
                        .buttonStyle(.primary)
                    }
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                Section("Schema's") {
                    ForEach(store.data.templates.sorted { MySchema.order($0.day) < MySchema.order($1.day) }) { template in
                        Button { store.startTemplate(template) } label: {
                            TemplateRow(template: template)
                        }
                        .disabled(store.data.activeWorkout != nil)
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) { store.deleteTemplate(template.id) } label: {
                                Label("Verwijder", systemImage: "trash")
                            }
                            Button { editingTemplate = template } label: {
                                Label("Bewerk", systemImage: "pencil")
                            }
                            .tint(Theme.card2)
                        }
                        .contextMenu {
                            Button { editingTemplate = template } label: { Label("Bewerk", systemImage: "pencil") }
                            Button(role: .destructive) { store.deleteTemplate(template.id) } label: { Label("Verwijder", systemImage: "trash") }
                        }
                    }
                    Button { creatingTemplate = true } label: {
                        Label("Nieuw schema", systemImage: "plus")
                    }
                }
                .listRowBackground(Theme.card)

                Section("Geschiedenis") {
                    if history.isEmpty {
                        Text("Nog geen trainingen. Start een schema of een lege training.")
                            .foregroundStyle(Theme.text2)
                    }
                    ForEach(history) { workout in
                        NavigationLink(value: workout) {
                            HistoryRow(workout: workout)
                        }
                    }
                    .onDelete { offsets in
                        let ids = offsets.map { history[$0].id }
                        ids.forEach { store.deleteWorkout($0) }
                    }
                }
                .listRowBackground(Theme.card)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle("Training")
            .navigationDestination(for: Workout.self) { workout in
                WorkoutDetailView(workout: workout)
            }
            .safeAreaInset(edge: .bottom) { WorkoutBar() }
            .sheet(item: $editingTemplate) { template in TemplateEditor(template: template) }
            .sheet(isPresented: $creatingTemplate) { TemplateEditor(template: nil) }
        }
    }
}

struct TemplateRow: View {
    @EnvironmentObject var store: Store
    let template: Template

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "list.bullet.rectangle")
                .font(.title3)
                .foregroundStyle(Color.white)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    if let day = template.day {
                        Text(MySchema.dayShort[day % 7])
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Theme.red.opacity(0.25), in: Capsule())
                    }
                    Text(template.name).font(.body.weight(.semibold))
                }
                .foregroundStyle(Color.white)
                Text(template.exercises.isEmpty ? "Nog geen oefeningen" : template.exercises.filter { store.exercise($0.exId).mobility != true }.map { store.exercise($0.exId).name }.joined(separator: ", "))
                    .font(.caption)
                    .foregroundStyle(Theme.text2)
                    .lineLimit(1)
            }
            Spacer()
            Image(systemName: "play.circle.fill")
                .font(.title2)
                .foregroundStyle(Theme.red)
        }
        .padding(.vertical, 4)
    }
}

struct HistoryRow: View {
    @EnvironmentObject var store: Store
    let workout: Workout

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(workout.name).font(.body.weight(.semibold))
                    if !workout.prs.isEmpty {
                        Label("\(workout.prs.count)", systemImage: "trophy.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.red)
                    }
                }
                Text("\(Day.relative(workout.date)) · \(Fmt.duration(workout.durationSeconds)) · \(store.setCount(workout)) sets")
                    .font(.caption)
                    .foregroundStyle(Theme.text2)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 0) {
                Text("\(Fmt.compact(store.volume(workout))) kg").font(.subheadline.weight(.semibold)).monospacedDigit()
                Text("volume").font(.caption2).foregroundStyle(Theme.text2)
            }
        }
    }
}

// MARK: - Training bekijken / samenvatting

struct WorkoutDetailView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let workout: Workout
    var isSummary: Bool = false
    @State private var confirmDelete = false
    @State private var savedTemplate = false

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if isSummary {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 48))
                        .foregroundStyle(Theme.red)
                    Text("\(workout.name) is opgeslagen.").foregroundStyle(Theme.text2)
                } else {
                    Text(Day.long(workout.date).capitalized)
                        .foregroundStyle(Theme.text2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    StatTile(label: "Duur", value: Fmt.duration(workout.durationSeconds)).card()
                    StatTile(label: "Volume", value: Fmt.num(store.volume(workout)), unit: "kg").card()
                    StatTile(label: "Sets", value: "\(store.setCount(workout))").card()
                    StatTile(label: "Records", value: "\(workout.prs.count)").card()
                }

                if !workout.prs.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("Nieuwe records", systemImage: "trophy.fill").font(.headline)
                        ForEach(workout.prs, id: \.self) { pr in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(store.exercise(pr.exId).name)
                                    Text(pr.kind).font(.caption).foregroundStyle(Theme.text2)
                                }
                                Spacer()
                                Text(pr.label).fontWeight(.semibold).monospacedDigit()
                            }
                        }
                    }
                    .card()
                }

                let levelUps = store.levelUps(workout)
                if !levelUps.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("Niveau gehaald: volgende keer zwaarder", systemImage: "arrow.up.circle.fill")
                            .font(.headline)
                        ForEach(levelUps, id: \.self) { up in
                            HStack {
                                Text(store.exercise(up.exId).name)
                                Spacer()
                                Text(up.text).fontWeight(.semibold).monospacedDigit()
                            }
                        }
                    }
                    .foregroundStyle(Color.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(Theme.red, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }

                ForEach(workout.exercises) { ex in
                    let info = store.exercise(ex.exId)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(info.name).font(.headline)
                            Spacer()
                            NavigationLink {
                                ExerciseStatsView(exId: ex.exId)
                            } label: {
                                Image(systemName: "chart.line.uptrend.xyaxis")
                            }
                        }
                        ForEach(Array(ex.sets.enumerated()), id: \.element.id) { index, s in
                            HStack {
                                Text(s.warmup ? "W" : "\(index + 1)")
                                    .foregroundStyle(Theme.text2)
                                    .frame(width: 24, alignment: .leading)
                                Text(describeSet(s, info.type)).monospacedDigit()
                                Spacer()
                            }
                            .font(.subheadline)
                        }
                    }
                    .card()
                }

                if !workout.note.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Notitie").font(.footnote).foregroundStyle(Theme.text2)
                        Text(workout.note)
                    }
                    .card()
                }

                Button {
                    store.repeatWorkout(workout)
                    dismiss()
                } label: {
                    Label("Herhaal deze training", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.secondary)
                .disabled(store.data.activeWorkout != nil)

                Button {
                    store.saveAsTemplate(workout)
                    savedTemplate = true
                } label: {
                    Label(savedTemplate ? "Opgeslagen als schema" : "Opslaan als schema", systemImage: savedTemplate ? "checkmark" : "square.and.arrow.down")
                }
                .buttonStyle(.secondary)
                .disabled(savedTemplate)

                Button(role: .destructive) { confirmDelete = true } label: {
                    Text("Training verwijderen").frame(maxWidth: .infinity, minHeight: 44)
                }
                .foregroundStyle(Theme.red)
            }
            .padding(16)
        }
        .background(Theme.bg)
        .navigationTitle(isSummary ? "Goed gedaan!" : workout.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                if isSummary {
                    Button("Sluit") { dismiss() }
                }
            }
        }
        .confirmationDialog("Deze training verwijderen?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Verwijderen", role: .destructive) {
                store.deleteWorkout(workout.id)
                dismiss()
            }
            Button("Annuleer", role: .cancel) {}
        }
    }
}

// MARK: - Schema bewerken

struct TemplateEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Template
    @State private var showPicker = false
    @State private var confirmDelete = false
    private let isNew: Bool

    init(template: Template?) {
        _draft = State(initialValue: template ?? Template(name: ""))
        isNew = template == nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Naam") {
                    TextField("Bijv. Push dag", text: $draft.name)
                }
                Section("Oefeningen") {
                    ForEach($draft.exercises) { $item in
                        let info = store.exercise(item.exId)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(info.name).font(.body.weight(.semibold))
                            if info.type == .cardio {
                                Text("Cardio").font(.caption).foregroundStyle(Theme.text2)
                            } else {
                                Stepper("\(item.sets) sets", value: $item.sets, in: 1...12)
                                Stepper(
                                    "\(Fmt.num(item.reps ?? 0)) \(info.type == .time ? "sec" : "reps")",
                                    value: Binding(get: { $item.wrappedValue.reps ?? 10 }, set: { $item.wrappedValue.reps = $0 }),
                                    in: 1...600,
                                    step: info.type == .time ? 5 : 1
                                )
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .onDelete { draft.exercises.remove(atOffsets: $0) }
                    .onMove { draft.exercises.move(fromOffsets: $0, toOffset: $1) }

                    Button { showPicker = true } label: {
                        Label("Oefening toevoegen", systemImage: "plus")
                    }
                }
                if !isNew {
                    Section {
                        Button("Schema verwijderen", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle(isNew ? "Nieuw schema" : "Schema bewerken")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuleer") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bewaar") {
                        var t = draft
                        let name = t.name.trimmingCharacters(in: .whitespaces)
                        t.name = name.isEmpty ? "Mijn schema" : name
                        store.saveTemplate(t)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .sheet(isPresented: $showPicker) {
                ExercisePicker { ex in
                    draft.exercises.append(TemplateExercise(exId: ex.id, sets: 3, reps: ex.type == .time ? 30 : (ex.type == .cardio ? nil : 10)))
                }
            }
            .confirmationDialog("Schema verwijderen?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Verwijderen", role: .destructive) {
                    store.deleteTemplate(draft.id)
                    dismiss()
                }
                Button("Annuleer", role: .cancel) {}
            }
        }
    }
}

// MARK: - Oefening kiezen

struct ExercisePicker: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    var onPick: (Exercise) -> Void
    @State private var query = ""
    @State private var muscle = ""
    @State private var showNew = false

    private var filtered: [Exercise] {
        let q = query.lowercased().trimmingCharacters(in: .whitespaces)
        return store.allExercises
            .filter { (muscle.isEmpty || $0.muscle == muscle) && (q.isEmpty || $0.name.lowercased().contains(q)) }
            .sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            chip("Alles", value: "")
                            ForEach(Library.muscles, id: \.self) { m in chip(m, value: m) }
                        }
                        .padding(.vertical, 4)
                    }
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                Section {
                    if filtered.isEmpty {
                        Text("Niets gevonden. Maak hieronder een eigen oefening.").foregroundStyle(Theme.text2)
                    }
                    ForEach(filtered) { ex in
                        Button {
                            onPick(ex)
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: Library.symbol(forMuscle: ex.muscle))
                                    .foregroundStyle(Color.white)
                                    .frame(width: 28)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(ex.name).foregroundStyle(Color.white)
                                    Text(ex.muscle + (ex.custom == true ? " · eigen" : ""))
                                        .font(.caption)
                                        .foregroundStyle(Theme.text2)
                                }
                            }
                        }
                    }
                }
                .listRowBackground(Theme.card)

                Section {
                    Button { showNew = true } label: { Label("Eigen oefening maken", systemImage: "plus") }
                }
                .listRowBackground(Theme.card)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Zoek oefening")
            .navigationTitle("Oefening kiezen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Sluit") { dismiss() } }
            }
            .sheet(isPresented: $showNew) {
                NewExerciseForm(initialName: query) { ex in
                    onPick(ex)
                    dismiss()
                }
            }
        }
    }

    private func chip(_ label: String, value: String) -> some View {
        Button { muscle = value } label: {
            Text(label)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .foregroundStyle(muscle == value ? Color.black : Color.white)
                .background(muscle == value ? Color.white : Theme.card, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct NewExerciseForm: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    var initialName: String = ""
    var onCreate: (Exercise) -> Void
    @State private var name = ""
    @State private var muscle = "Borst"
    @State private var type: ExerciseType = .weight

    var body: some View {
        NavigationStack {
            Form {
                TextField("Naam, bijv. Cable kickback", text: $name)
                Picker("Spiergroep", selection: $muscle) {
                    ForEach(Library.muscles, id: \.self) { Text($0).tag($0) }
                }
                Picker("Type", selection: $type) {
                    ForEach(ExerciseType.allCases) { Text($0.label).tag($0) }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle("Eigen oefening")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { if name.isEmpty { name = initialName } }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuleer") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Voeg toe") {
                        let ex = store.addCustomExercise(name: name.trimmingCharacters(in: .whitespaces), muscle: muscle, type: type)
                        dismiss()
                        onCreate(ex)
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
