import SwiftUI
import UIKit

/// Scherm tijdens een training: sets afvinken, rusttimer, oefeningen toevoegen.
struct ActiveWorkoutView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var rest: RestTimer
    @State private var showPicker = false
    @State private var replacingId: String? = nil
    @State private var confirmCancel = false
    @State private var confirmFinish = false
    @State private var message: String? = nil

    var body: some View {
        NavigationStack {
            Group {
                if let workout = store.data.activeWorkout {
                    content(workout)
                } else {
                    Color.clear
                }
            }
            .background(Theme.bg)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { store.showWorkout = false } label: {
                        Image(systemName: "chevron.down")
                    }
                    .accessibilityLabel("Verbergen")
                }
                ToolbarItem(placement: .principal) { header }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Klaar") { finishTapped() }.fontWeight(.semibold)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Gereed") { hideKeyboard() }
                }
            }
            .overlay(alignment: .top) {
                if let message = message {
                    Text(message)
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Theme.card2, in: Capsule())
                        .padding(.top, 8)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .onAppear {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) { self.message = nil }
                        }
                }
            }
            .animation(.easeInOut, value: message)
            .sheet(isPresented: $showPicker) {
                ExercisePicker { ex in
                    if let id = replacingId {
                        store.replaceExercise(id, with: ex.id)
                    } else {
                        store.addExercise(ex.id)
                    }
                    replacingId = nil
                }
                .environmentObject(store)
            }
            .confirmationDialog(cancelTitle, isPresented: $confirmCancel, titleVisibility: .visible) {
                Button("Training weggooien", role: .destructive) {
                    rest.stop()
                    store.discardWorkout()
                }
                Button("Doorgaan", role: .cancel) {}
            }
            .confirmationDialog("Training afronden?", isPresented: $confirmFinish, titleVisibility: .visible) {
                Button("Afronden") { finish() }
                Button("Annuleer", role: .cancel) {}
            } message: {
                Text(openSetsMessage)
            }
        }
    }

    private var header: some View {
        VStack(spacing: 0) {
            Text(store.data.activeWorkout?.name ?? "Training")
                .font(.headline)
                .lineLimit(1)
            if let start = store.data.activeWorkout?.startDate {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(Fmt.clock(context.date.timeIntervalSince(start)))
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(Theme.text2)
                }
            }
        }
    }

    private func content(_ workout: Workout) -> some View {
        ScrollView {
            VStack(spacing: 12) {
                TextField("Naam van de training", text: nameBinding)
                    .font(.title3.weight(.semibold))
                    .padding(12)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                if workout.exercises.isEmpty {
                    ContentUnavailableView("Nog geen oefeningen", systemImage: "dumbbell", description: Text("Voeg je eerste oefening toe."))
                }

                ForEach(workout.exercises) { ex in
                    ExerciseCard(
                        exercise: ex,
                        workoutStart: workout.start,
                        isFirst: ex.id == workout.exercises.first?.id,
                        isLast: ex.id == workout.exercises.last?.id,
                        onReplace: {
                            replacingId = ex.id
                            showPicker = true
                        },
                        message: $message
                    )
                }

                Button {
                    replacingId = nil
                    showPicker = true
                } label: {
                    Label("Oefening toevoegen", systemImage: "plus")
                }
                .buttonStyle(.secondary)

                TextField("Notitie (optioneel)", text: noteBinding, axis: .vertical)
                    .lineLimit(2...5)
                    .padding(12)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                Button { finishTapped() } label: {
                    Label("Training afronden", systemImage: "checkmark")
                }
                .buttonStyle(.primary)

                Button("Training annuleren", role: .destructive) { confirmCancel = true }
                    .foregroundStyle(Theme.red)
                    .padding(.top, 4)
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) { RestBar() }
    }

    private var nameBinding: Binding<String> {
        Binding(
            get: { store.data.activeWorkout?.name ?? "" },
            set: { value in store.updateActive { $0.name = value } }
        )
    }

    private var noteBinding: Binding<String> {
        Binding(
            get: { store.data.activeWorkout?.note ?? "" },
            set: { value in store.updateActive { $0.note = value } }
        )
    }

    private var doneSets: Int {
        store.data.activeWorkout?.exercises.reduce(0) { $0 + $1.sets.filter { $0.done }.count } ?? 0
    }

    private var openSets: Int {
        store.data.activeWorkout?.exercises.reduce(0) { $0 + $1.sets.filter { !$0.done }.count } ?? 0
    }

    private var cancelTitle: String {
        doneSets == 0 ? "Je hebt nog geen sets afgevinkt. Training weggooien?" : "Training annuleren? Je afgevinkte sets gaan verloren."
    }

    private var openSetsMessage: String {
        openSets > 0 ? "\(openSets) set(s) zijn niet afgevinkt en worden niet opgeslagen." : "Alle sets zijn afgevinkt."
    }

    private func finishTapped() {
        hideKeyboard()
        if doneSets == 0 {
            confirmCancel = true
        } else {
            confirmFinish = true
        }
    }

    private func finish() {
        rest.stop()
        guard let finished = store.finishWorkout() else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            store.finishedWorkout = finished
        }
    }
}

// MARK: - Kaart per oefening

struct SetColumn {
    let key: WritableKeyPath<WorkoutSet, Double?>
    let label: String
    let decimal: Bool

    static func columns(for type: ExerciseType) -> [SetColumn] {
        switch type {
        case .weight:
            return [SetColumn(key: \.kg, label: "KG", decimal: true), SetColumn(key: \.reps, label: "REPS", decimal: false)]
        case .reps:
            return [SetColumn(key: \.kg, label: "+KG", decimal: true), SetColumn(key: \.reps, label: "REPS", decimal: false)]
        case .time:
            return [SetColumn(key: \.seconds, label: "SEC", decimal: false)]
        case .cardio:
            return [SetColumn(key: \.minutes, label: "MIN", decimal: true), SetColumn(key: \.km, label: "KM", decimal: true)]
        }
    }
}

struct ExerciseCard: View {
    @EnvironmentObject var store: Store
    let exercise: WorkoutExercise
    let workoutStart: Double
    let isFirst: Bool
    let isLast: Bool
    var onReplace: () -> Void
    @Binding var message: String?

    var body: some View {
        let info = store.exercise(exercise.exId)
        let previous = store.previousSets(exercise.exId, before: workoutStart)
        let advice = store.advice(for: exercise, start: workoutStart)
        let columns = SetColumn.columns(for: info.type)

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(info.name).font(.headline)
                Spacer()
                Menu {
                    Button { store.moveExercise(exercise.id, by: -1) } label: { Label("Omhoog", systemImage: "arrow.up") }
                        .disabled(isFirst)
                    Button { store.moveExercise(exercise.id, by: 1) } label: { Label("Omlaag", systemImage: "arrow.down") }
                        .disabled(isLast)
                    Button { onReplace() } label: { Label("Vervang oefening", systemImage: "arrow.triangle.2.circlepath") }
                    Button(role: .destructive) { store.removeExercise(exercise.id) } label: { Label("Verwijder oefening", systemImage: "trash") }
                } label: {
                    Image(systemName: "ellipsis")
                        .foregroundStyle(Color.white)
                        .frame(width: 36, height: 36)
                        .background(Theme.card2, in: Circle())
                }
            }

            if let advice = advice {
                AdviceBanner(advice: advice)
            }

            HStack(spacing: 8) {
                Text("SET").frame(width: 30)
                Text("VORIGE").frame(maxWidth: .infinity)
                ForEach(columns.indices, id: \.self) { i in
                    Text(columns[i].label).frame(width: 62)
                }
                Image(systemName: "checkmark").frame(width: 38)
            }
            .font(.caption2.weight(.semibold))
            .foregroundStyle(Theme.text3)

            ForEach(exercise.sets) { workoutSet in
                let working = store.workingIndex(of: workoutSet.id, in: exercise)
                SetRow(
                    exercise: exercise,
                    item: workoutSet,
                    number: workoutSet.warmup ? "W" : "\(working + 1)",
                    previous: workoutSet.warmup ? nil : (working < previous.count ? previous[working] : nil),
                    placeholder: store.placeholder(for: exercise, workingIndex: workoutSet.warmup ? 0 : working, start: workoutStart),
                    type: info.type,
                    columns: columns,
                    message: $message
                )
            }

            Button { store.addSet(exercise: exercise.id) } label: {
                Label("Set", systemImage: "plus")
            }
            .buttonStyle(.secondary)
        }
        .card(padding: 14)
    }
}

struct SetRow: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var rest: RestTimer
    let exercise: WorkoutExercise
    let item: WorkoutSet
    let number: String
    let previous: WorkoutSet?
    let placeholder: WorkoutSet
    let type: ExerciseType
    let columns: [SetColumn]
    @Binding var message: String?

    var body: some View {
        HStack(spacing: 8) {
            Menu {
                Button(item.warmup ? "Markeer als werkset" : "Markeer als warming-up") {
                    store.toggleWarmup(exercise: exercise.id, set: item.id)
                }
                Button("Verwijder set", role: .destructive) {
                    store.deleteSet(exercise: exercise.id, set: item.id)
                }
            } label: {
                Text(number)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.text2)
                    .frame(width: 30, height: 38)
            }

            Button {
                store.copyPrevious(exercise: exercise.id, set: item.id)
            } label: {
                Text(previous.map { describeSet($0, type) } ?? "–")
                    .font(.caption)
                    .foregroundStyle(Theme.text3)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, minHeight: 38)
            }
            .buttonStyle(.plain)
            .disabled(previous == nil)

            ForEach(columns.indices, id: \.self) { i in
                let column = columns[i]
                NumberField(
                    value: binding(column.key),
                    placeholder: Fmt.input(placeholder[keyPath: column.key]),
                    decimal: column.decimal
                )
                .font(.body.weight(.semibold))
                .frame(width: 62, height: 38)
                .background(item.done ? Color.clear : Theme.card2, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            }

            Button { toggle() } label: {
                Image(systemName: "checkmark")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(item.done ? Color.white : Theme.text3)
                    .frame(width: 38, height: 38)
                    .background(item.done ? Theme.red : Theme.card2, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.done ? "Set niet afgevinkt maken" : "Set afvinken")
        }
        .background(item.done ? Theme.red.opacity(0.14) : Color.clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func binding(_ key: WritableKeyPath<WorkoutSet, Double?>) -> Binding<Double?> {
        let exId = exercise.id
        let setId = item.id
        return Binding(
            get: {
                let ex = store.data.activeWorkout?.exercises.first(where: { $0.id == exId })
                let current = ex?.sets.first(where: { $0.id == setId })
                return current?[keyPath: key] ?? nil
            },
            set: { newValue in
                store.updateSet(exercise: exId, set: setId) { $0[keyPath: key] = newValue }
            }
        )
    }

    private func toggle() {
        hideKeyboard()
        switch store.toggleSet(exercise: exercise.id, set: item.id) {
        case .checked(let t):
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            if t != .cardio && store.data.profile.restSec > 0 {
                rest.start(store.data.profile.restSec)
            }
            if let current = store.data.activeWorkout?.exercises.first(where: { $0.id == exercise.id }),
               let levelText = store.liveLevelMessage(for: current) {
                message = levelText
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
        case .unchecked:
            break
        case .invalid(let text):
            if !text.isEmpty { message = text }
        }
    }
}

// MARK: - Niveau-advies

struct AdviceBanner: View {
    let advice: Advice

    private var highlighted: Bool { advice.kind == .levelUp }

    private var symbol: String {
        switch advice.kind {
        case .levelUp: return "arrow.up.circle.fill"
        case .deload: return "arrow.down.circle"
        case .start, .keepGoing: return "target"
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(Color.white)
            VStack(alignment: .leading, spacing: 2) {
                Text(advice.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.white)
                Text(advice.detail)
                    .font(.caption)
                    .foregroundStyle(highlighted ? Color.white.opacity(0.88) : Theme.text2)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(highlighted ? Theme.red : Theme.card2, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - Rusttimer-balk

struct RestBar: View {
    @EnvironmentObject var rest: RestTimer

    var body: some View {
        if rest.isRunning {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Rust").font(.caption).foregroundStyle(Theme.text2)
                    Text(Fmt.clock(rest.remaining))
                        .font(.title2.weight(.bold))
                        .monospacedDigit()
                }
                .frame(minWidth: 70, alignment: .leading)
                Spacer()
                Button("−15") { rest.adjust(-15) }
                    .buttonStyle(.bordered)
                    .tint(Color.white)
                Button("+15") { rest.adjust(15) }
                    .buttonStyle(.bordered)
                    .tint(Color.white)
                Button("Klaar") { rest.stop() }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.red)
            }
            .padding(14)
            .background(Theme.card2, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .padding(.horizontal, 12)
            .padding(.bottom, 6)
        }
    }
}
