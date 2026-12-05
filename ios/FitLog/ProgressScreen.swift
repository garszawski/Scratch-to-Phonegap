import SwiftUI
import Charts

struct DayValue: Identifiable {
    let date: Date
    let value: Double
    var id: Date { date }
}

struct ProgressScreen: View {
    @EnvironmentObject var store: Store
    @State private var range = 91
    @State private var selectedDate: Date? = nil
    @State private var measureKey = "waist"
    @State private var showWeight = false
    @State private var showMeasure = false

    /// Begin van de gekozen periode (nooit vóór de eerste gegevens).
    private var from: String {
        let start = Day.add(Day.today, days: -range)
        return max(start, min(store.firstDataDate, Day.add(Day.today, days: -30)))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    Picker("Periode", selection: $range) {
                        Text("1M").tag(30)
                        Text("3M").tag(91)
                        Text("6M").tag(182)
                        Text("1J").tag(365)
                        Text("Alles").tag(36500)
                    }
                    .pickerStyle(.segmented)

                    weightCard
                    caloriesCard
                    trainingCard
                    exercisesCard
                    measuresCard
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Theme.bg)
            .navigationTitle("Voortgang")
            .navigationDestination(for: String.self) { exId in ExerciseStatsView(exId: exId) }
            .safeAreaInset(edge: .bottom) { WorkoutBar() }
            .sheet(isPresented: $showWeight) { WeightSheet() }
            .sheet(isPresented: $showMeasure) { MeasurementSheet() }
        }
    }

    // MARK: Gewicht

    private var weightCard: some View {
        let all = store.sortedWeights
        let points = all.filter { $0.date >= from }
        let trend = Store.trend(all).filter { $0.date >= from }
        let delta: Double? = trend.count > 1 ? trend[trend.count - 1].kg - trend[0].kg : nil
        let goal = store.data.profile.goalWeightKg
        let selected: WeightEntry? = selectedDate.flatMap { date in
            trend.min { abs(Day.date($0.date).timeIntervalSince(date)) < abs(Day.date($1.date).timeIntervalSince(date)) }
        }

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Gewicht").font(.headline)
                Spacer()
                Button { showWeight = true } label: { Label("Weging", systemImage: "plus") }
                    .font(.subheadline)
            }
            HStack(spacing: 16) {
                StatTile(label: "Nu (trend)", value: Fmt.kg(trend.last?.kg ?? store.currentWeight), unit: "kg")
                StatTile(label: "Verandering", value: delta.map { ($0 > 0 ? "+" : "") + Fmt.kg($0) } ?? "–", unit: "kg")
                if let goal = goal {
                    StatTile(label: "Tot doel", value: Fmt.kg(abs(store.currentWeight - goal)), unit: "kg")
                }
            }
            if points.isEmpty {
                emptyChart("Nog geen wegingen in deze periode.")
            } else {
                Text(selected.map { "\(Day.short($0.date)) · trend \(Fmt.kg($0.kg)) kg" } ?? "Tik of sleep over de grafiek voor details")
                    .font(.caption)
                    .foregroundStyle(Theme.text2)
                Chart {
                    ForEach(points) { w in
                        PointMark(x: .value("Datum", Day.date(w.date), unit: .day), y: .value("Weging", w.kg))
                            .foregroundStyle(Color.white.opacity(0.35))
                            .symbolSize(18)
                    }
                    ForEach(trend) { w in
                        LineMark(x: .value("Datum", Day.date(w.date), unit: .day), y: .value("Trend", w.kg))
                            .foregroundStyle(Theme.red)
                            .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                            .interpolationMethod(.monotone)
                    }
                    if let goal = goal {
                        RuleMark(y: .value("Doel", goal))
                            .foregroundStyle(Color.white.opacity(0.35))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    }
                    if let s = selected {
                        RuleMark(x: .value("Gekozen", Day.date(s.date), unit: .day))
                            .foregroundStyle(Color.white.opacity(0.3))
                        PointMark(x: .value("Datum", Day.date(s.date), unit: .day), y: .value("Trend", s.kg))
                            .foregroundStyle(Theme.red)
                            .symbolSize(70)
                    }
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .chartXSelection(value: $selectedDate)
                .frame(height: 200)
            }
            Text("De trendlijn middelt dagelijkse schommelingen (vocht, zout) weg. Weeg je het liefst elke ochtend.")
                .font(.caption)
                .foregroundStyle(Theme.text3)
        }
        .card()
    }

    // MARK: Calorieën

    private var caloriesCard: some View {
        let today = Day.today
        let byDay = Dictionary(grouping: store.data.foodLog.filter { $0.date >= from }, by: { $0.date })
        let span = Day.between(from, today) + 1
        let daily = span <= 31
        var bars: [DayValue] = []
        if daily {
            for i in stride(from: span - 1, through: 0, by: -1) {
                let d = Day.add(today, days: -i)
                bars.append(DayValue(date: Day.date(d), value: Store.sum(byDay[d] ?? []).kcal))
            }
        } else {
            var week = Day.weekStart(from)
            while week <= today {
                let days = (0..<7).map { Day.add(week, days: $0) }.filter { $0 <= today }
                let logged = days.compactMap { byDay[$0] }.filter { !$0.isEmpty }
                let avg = logged.isEmpty ? 0 : logged.reduce(0) { $0 + Store.sum($1).kcal } / Double(logged.count)
                bars.append(DayValue(date: Day.date(week), value: avg.rounded()))
                week = Day.add(week, days: 7)
            }
        }
        let loggedDays = byDay.values.filter { !$0.isEmpty }
        let avgKcal: Double? = loggedDays.isEmpty ? nil : loggedDays.reduce(0) { $0 + Store.sum($1).kcal } / Double(loggedDays.count)
        let avgProtein: Double? = loggedDays.isEmpty ? nil : loggedDays.reduce(0) { $0 + Store.sum($1).p } / Double(loggedDays.count)
        let target = store.data.profile.targets

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Calorieën").font(.headline)
                Spacer()
                Text(daily ? "per dag" : "gem. per week").font(.caption).foregroundStyle(Theme.text2)
            }
            HStack(spacing: 16) {
                StatTile(label: "Gemiddeld", value: avgKcal.map { Fmt.num($0) } ?? "–", unit: "kcal")
                StatTile(label: "Eiwit gem.", value: avgProtein.map { Fmt.num($0) } ?? "–", unit: "/ \(Fmt.num(target.p)) g")
            }
            if loggedDays.isEmpty {
                emptyChart("Nog niets gelogd in deze periode.")
            } else {
                Chart {
                    ForEach(bars) { b in
                        BarMark(x: .value("Datum", b.date, unit: daily ? .day : .weekOfYear), y: .value("kcal", b.value))
                            .foregroundStyle(Theme.red)
                            .cornerRadius(3)
                    }
                    RuleMark(y: .value("Doel", target.kcal))
                        .foregroundStyle(Color.white.opacity(0.4))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .annotation(position: .top, alignment: .trailing) {
                            Text("doel").font(.caption2).foregroundStyle(Theme.text2)
                        }
                }
                .frame(height: 180)
            }
        }
        .card()
    }

    // MARK: Training

    private var trainingCard: some View {
        let today = Day.today
        let workouts = store.data.workouts.filter { $0.date >= from }
        var weeks: [DayValue] = []
        var week = Day.weekStart(from)
        while week <= today {
            let end = Day.add(week, days: 6)
            let count = store.data.workouts.filter { $0.date >= week && $0.date <= end }.count
            weeks.append(DayValue(date: Day.date(week), value: Double(count)))
            week = Day.add(week, days: 7)
        }
        if weeks.count > 26 { weeks = Array(weeks.suffix(26)) }
        let volume = workouts.reduce(0) { $0 + store.volume($1) }
        let avgMinutes = workouts.isEmpty ? 0 : workouts.reduce(0) { $0 + $1.durationSeconds / 60 } / Double(workouts.count)
        let goal = store.data.profile.weeklyWorkouts

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Trainingen per week").font(.headline)
                Spacer()
                Text("doel \(goal)×").font(.caption).foregroundStyle(Theme.text2)
            }
            HStack(spacing: 16) {
                StatTile(label: "Trainingen", value: "\(workouts.count)")
                StatTile(label: "Volume", value: Fmt.compact(volume), unit: "kg")
                StatTile(label: "Gem. duur", value: Fmt.num(avgMinutes), unit: "min")
            }
            if workouts.isEmpty {
                emptyChart("Nog geen trainingen in deze periode.")
            } else {
                Chart {
                    ForEach(weeks) { w in
                        BarMark(x: .value("Week", w.date, unit: .weekOfYear), y: .value("Trainingen", w.value))
                            .foregroundStyle(Theme.red)
                            .cornerRadius(3)
                    }
                    RuleMark(y: .value("Doel", Double(goal)))
                        .foregroundStyle(Color.white.opacity(0.4))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                }
                .frame(height: 160)
            }
        }
        .card()
    }

    // MARK: Oefeningen

    private var exercisesCard: some View {
        var counts: [String: Int] = [:]
        for w in store.data.workouts {
            for e in w.exercises { counts[e.exId, default: 0] += 1 }
        }
        let top = counts.sorted { $0.value > $1.value }.prefix(8).map { $0.key }

        return VStack(alignment: .leading, spacing: 4) {
            Text("Kracht per oefening").font(.headline).padding(.bottom, 6)
            if top.isEmpty {
                Text("Rond een training af om je krachtprogressie te zien.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.text2)
            }
            ForEach(top, id: \.self) { exId in
                let info = store.exercise(exId)
                let b = store.bests(exId)
                NavigationLink(value: exId) {
                    HStack(spacing: 12) {
                        Image(systemName: Library.symbol(forMuscle: info.muscle))
                            .foregroundStyle(Color.white)
                            .frame(width: 28)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(info.name).foregroundStyle(Color.white)
                            Text("\(counts[exId] ?? 0)× gedaan").font(.caption).foregroundStyle(Theme.text2)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 0) {
                            Text(bestText(info.type, b)).fontWeight(.semibold).monospacedDigit().foregroundStyle(Color.white)
                            Text(info.type == .weight ? "geschatte 1RM" : "record").font(.caption2).foregroundStyle(Theme.text2)
                        }
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(Theme.text3)
                    }
                    .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
            }
        }
        .card()
    }

    private func bestText(_ type: ExerciseType, _ b: Bests) -> String {
        switch type {
        case .weight: return "\(Fmt.kg(b.e1rm)) kg"
        case .reps: return "\(Fmt.num(b.reps)) reps"
        case .time: return "\(Fmt.num(b.seconds)) s"
        case .cardio: return "\(Fmt.num(b.km, 1)) km"
        }
    }

    // MARK: Lichaamsmaten

    private var measuresCard: some View {
        let def = Library.measures.first { $0.key == measureKey } ?? Library.measures[0]
        let points = store.data.measurements
            .sorted { $0.date < $1.date }
            .compactMap { m -> DayValue? in
                guard let v = m[def.key] else { return nil }
                return DayValue(date: Day.date(m.date), value: v)
            }

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Lichaamsmaten").font(.headline)
                Spacer()
                Button { showMeasure = true } label: { Label("Meting", systemImage: "plus") }
                    .font(.subheadline)
            }
            Picker("Maat", selection: $measureKey) {
                ForEach(Library.measures) { m in Text(m.label).tag(m.key) }
            }
            .pickerStyle(.menu)
            .tint(Color.white)
            if points.isEmpty {
                emptyChart("Nog geen metingen voor \(def.label.lowercased()).")
            } else {
                Text("Laatste: \(Fmt.num(points[points.count - 1].value, 1)) \(def.unit)")
                    .font(.subheadline)
                    .foregroundStyle(Theme.text2)
                Chart {
                    ForEach(points) { p in
                        LineMark(x: .value("Datum", p.date, unit: .day), y: .value("Waarde", p.value))
                            .foregroundStyle(Theme.red)
                            .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        PointMark(x: .value("Datum", p.date, unit: .day), y: .value("Waarde", p.value))
                            .foregroundStyle(Theme.red)
                    }
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 170)
            }
        }
        .card()
    }

    private func emptyChart(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(Theme.text2)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 120)
            .background(Theme.card2.opacity(0.5), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - Detail per oefening

struct ExerciseSession {
    let workout: Workout
    let sets: [WorkoutSet]
}

struct ExerciseStatsView: View {
    @EnvironmentObject var store: Store
    let exId: String

    var body: some View {
        let info = store.exercise(exId)
        let sessions: [ExerciseSession] = store.data.workouts
            .sorted { $0.start < $1.start }
            .compactMap { w -> ExerciseSession? in
                let sets = w.exercises.filter { $0.exId == exId }.flatMap { $0.sets.filter { $0.done && !$0.warmup } }
                return sets.isEmpty ? nil : ExerciseSession(workout: w, sets: sets)
            }
        let points = sessions.map { DayValue(date: $0.workout.startDate, value: metric(info.type, $0.sets)) }
        let b = store.bests(exId)

        let nextStep = store.advice(for: WorkoutExercise(exId: exId), start: .infinity)

        ScrollView {
            VStack(spacing: 12) {
                if let nextStep = nextStep, !sessions.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Volgende training").font(.footnote).foregroundStyle(Theme.text2)
                        AdviceBanner(advice: nextStep)
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text(metricName(info.type)).font(.headline)
                    if points.isEmpty {
                        Text("Nog geen gegevens voor deze oefening.")
                            .foregroundStyle(Theme.text2)
                            .frame(maxWidth: .infinity, minHeight: 120)
                    } else {
                        Chart {
                            ForEach(points) { p in
                                AreaMark(x: .value("Datum", p.date, unit: .day), y: .value("Waarde", p.value))
                                    .foregroundStyle(Theme.red.opacity(0.12))
                                LineMark(x: .value("Datum", p.date, unit: .day), y: .value("Waarde", p.value))
                                    .foregroundStyle(Theme.red)
                                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                                PointMark(x: .value("Datum", p.date, unit: .day), y: .value("Waarde", p.value))
                                    .foregroundStyle(Theme.red)
                            }
                        }
                        .chartYScale(domain: .automatic(includesZero: false))
                        .frame(height: 200)
                    }
                    if info.type == .weight {
                        Text("Geschatte 1RM (Epley: gewicht × (1 + reps/30)) laat zien of je sterker wordt, ook als je met verschillende herhalingen traint.")
                            .font(.caption)
                            .foregroundStyle(Theme.text3)
                    }
                }
                .card()

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    switch info.type {
                    case .weight:
                        StatTile(label: "Zwaarste gewicht", value: Fmt.kg(b.kg), unit: "kg").card()
                        StatTile(label: "Geschatte 1RM", value: Fmt.kg(b.e1rm), unit: "kg").card()
                        StatTile(label: "Meeste reps", value: Fmt.num(b.reps)).card()
                    case .reps:
                        StatTile(label: "Meeste reps", value: Fmt.num(b.reps)).card()
                    case .time:
                        StatTile(label: "Langste tijd", value: Fmt.num(b.seconds), unit: "s").card()
                    case .cardio:
                        StatTile(label: "Langste afstand", value: Fmt.num(b.km, 1), unit: "km").card()
                    }
                    StatTile(label: "Sessies", value: "\(sessions.count)").card()
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Geschiedenis").font(.headline)
                    if sessions.isEmpty {
                        Text("Nog geen sessies.").foregroundStyle(Theme.text2)
                    }
                    ForEach(sessions.reversed(), id: \.workout.id) { session in
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text(Day.relative(session.workout.date)).fontWeight(.semibold)
                                Spacer()
                                Text(metricText(info.type, metric(info.type, session.sets))).monospacedDigit()
                            }
                            Text(session.sets.map { describeSet($0, info.type) }.joined(separator: "  ·  "))
                                .font(.caption)
                                .foregroundStyle(Theme.text2)
                        }
                        .padding(.vertical, 4)
                    }
                }
                .card()
            }
            .padding(16)
        }
        .background(Theme.bg)
        .navigationTitle(info.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func metric(_ type: ExerciseType, _ sets: [WorkoutSet]) -> Double {
        switch type {
        case .weight: return sets.map { Store.e1rm($0.kg, $0.reps) }.max() ?? 0
        case .reps: return sets.map { $0.reps ?? 0 }.max() ?? 0
        case .time: return sets.map { $0.seconds ?? 0 }.max() ?? 0
        case .cardio: return sets.map { $0.km ?? 0 }.max() ?? 0
        }
    }

    private func metricName(_ type: ExerciseType) -> String {
        switch type {
        case .weight: return "Geschatte 1RM"
        case .reps: return "Meeste herhalingen"
        case .time: return "Langste tijd"
        case .cardio: return "Afstand"
        }
    }

    private func metricText(_ type: ExerciseType, _ value: Double) -> String {
        switch type {
        case .weight: return "\(Fmt.kg(value)) kg"
        case .reps: return Fmt.num(value)
        case .time: return "\(Fmt.num(value)) s"
        case .cardio: return "\(Fmt.num(value, 1)) km"
        }
    }
}

// MARK: - Weging

struct WeightSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var kg: Double? = nil
    @State private var date = Date()
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("Gewicht")
                        Spacer()
                        NumberField(value: $kg, placeholder: "0", decimal: true, alignment: .trailing)
                            .font(.title3.weight(.semibold))
                            .frame(width: 110)
                        Text("kg").foregroundStyle(Theme.text2)
                    }
                    DatePicker("Datum", selection: $date, in: ...Date(), displayedComponents: .date)
                }
                .listRowBackground(Theme.card)

                let recent = Array(store.sortedWeights.suffix(8).reversed())
                if !recent.isEmpty {
                    Section("Laatste wegingen") {
                        ForEach(recent) { w in
                            HStack {
                                Text("\(Fmt.kg(w.kg)) kg").monospacedDigit()
                                Spacer()
                                Text(Day.relative(w.date)).foregroundStyle(Theme.text2)
                            }
                        }
                        .onDelete { offsets in
                            offsets.map { recent[$0].date }.forEach { store.setWeight($0, nil) }
                        }
                    }
                    .listRowBackground(Theme.card)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle("Weging")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                guard !loaded else { return }
                loaded = true
                kg = store.data.weights.first(where: { $0.date == Day.today })?.kg ?? store.currentWeight
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuleer") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bewaar") {
                        if let value = kg, value > 20, value < 400 {
                            store.setWeight(Day.key(from: date), value)
                            dismiss()
                        }
                    }
                    .fontWeight(.semibold)
                    .disabled(!((kg ?? 0) > 20 && (kg ?? 0) < 400))
                }
            }
        }
    }
}

// MARK: - Lichaamsmaten invoeren

struct MeasurementSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date()
    @State private var values: [String: Double] = [:]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("Datum", selection: $date, in: ...Date(), displayedComponents: .date)
                }
                .listRowBackground(Theme.card)
                Section {
                    ForEach(Library.measures) { def in
                        HStack {
                            Text(def.label)
                            Spacer()
                            NumberField(value: binding(def.key), placeholder: "–", decimal: true, alignment: .trailing)
                                .frame(width: 90)
                            Text(def.unit).foregroundStyle(Theme.text2).frame(width: 28, alignment: .leading)
                        }
                    }
                } footer: {
                    Text("Meet steeds op hetzelfde moment, bijvoorbeeld 's ochtends. Taille: ter hoogte van de navel.")
                }
                .listRowBackground(Theme.card)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle("Lichaamsmaten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuleer") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bewaar") {
                        var m = BodyMeasurement(date: Day.key(from: date))
                        for (key, value) in values where value > 0 { m[key] = (value * 10).rounded() / 10 }
                        store.saveMeasurement(m)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(values.values.allSatisfy { $0 <= 0 })
                }
            }
        }
    }

    private func binding(_ key: String) -> Binding<Double?> {
        Binding(
            get: { values[key] },
            set: { values[key] = $0 }
        )
    }
}
