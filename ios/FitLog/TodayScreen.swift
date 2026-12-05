import SwiftUI
import Charts

struct TodayScreen: View {
    @EnvironmentObject var store: Store
    @Binding var tab: Int
    @State private var showAddFood = false
    @State private var showWeight = false

    private var greeting: String {
        let h = Calendar.current.component(.hour, from: Date())
        let base = h < 6 ? "Goedenacht" : h < 12 ? "Goedemorgen" : h < 18 ? "Goedemiddag" : "Goedenavond"
        let name = store.data.profile.name.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? base : "\(base), \(name)"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    Text(Day.long(Day.today).capitalized)
                        .font(.subheadline)
                        .foregroundStyle(Theme.text2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 4)

                    PlannerBanner()

                    todayTrainingCard

                    TodayMealsCard()

                    Button { tab = 2 } label: {
                        CalorieSummary(totals: store.totals(Day.today), targets: store.data.profile.targets)
                    }
                    .buttonStyle(.plain)

                    HStack(spacing: 10) {
                        Button { showAddFood = true } label: { Label("Eten", systemImage: "plus") }
                            .buttonStyle(.primary)
                        Button {
                            if store.data.activeWorkout != nil { store.showWorkout = true } else { tab = 1 }
                        } label: {
                            Label(store.data.activeWorkout != nil ? "Verder" : "Training", systemImage: "play.fill")
                        }
                        .buttonStyle(.secondary)
                        Button { showWeight = true } label: { Label("Gewicht", systemImage: "scalemass.fill") }
                            .buttonStyle(.secondary)
                    }

                    weekCard

                    HStack(spacing: 12) {
                        weightTile
                        waterTile
                    }

                    if store.data.weights.count >= 2 {
                        trendCard
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Theme.bg)
            .navigationTitle(greeting)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if store.streak > 0 {
                        Label("\(store.streak)", systemImage: "flame.fill")
                            .labelStyle(.titleAndIcon)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.white)
                    }
                }
            }
            .safeAreaInset(edge: .bottom) { WorkoutBar() }
            .sheet(isPresented: $showAddFood) { AddFoodSheet(meal: Meal.current, date: Day.today) }
            .sheet(isPresented: $showWeight) { WeightSheet() }
        }
    }

    // MARK: Training van vandaag (uit je schema)

    @ViewBuilder
    private var todayTrainingCard: some View {
        let weekday = Calendar.current.component(.weekday, from: Date()) - 1
        let trainedToday = store.data.workouts.contains { $0.date == Day.today }
        if let template = store.data.templates.first(where: { $0.day == weekday }),
           !trainedToday, store.data.activeWorkout == nil {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Training van vandaag").font(.footnote).foregroundStyle(Theme.text2)
                    Text(template.name).font(.title3.weight(.bold))
                    Text("\(template.exercises.filter { store.exercise($0.exId).mobility != true }.count) oefeningen + warming-up")
                        .font(.caption)
                        .foregroundStyle(Theme.text2)
                }
                Spacer()
                Button { store.startTemplate(template) } label: {
                    Label("Start", systemImage: "play.fill")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .foregroundStyle(Color.white)
                        .background(Theme.red, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .card()
        }
    }

    // MARK: Training deze week

    private var weekCard: some View {
        let start = Day.weekStart(Day.today)
        let end = Day.add(start, days: 6)
        let days = (0..<7).map { Day.add(start, days: $0) }
        let thisWeek = store.data.workouts.filter { $0.date >= start && $0.date <= end }
        let trained = Set(thisWeek.map { $0.date })
        let goal = store.data.profile.weeklyWorkouts
        let letters = ["M", "D", "W", "D", "V", "Z", "Z"]
        let last = store.data.workouts.max { $0.start < $1.start }

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Training deze week").font(.headline)
                Spacer()
                Button("Alles") { tab = 1 }.font(.subheadline)
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("\(thisWeek.count)").font(.system(size: 34, weight: .bold)).monospacedDigit()
                Text("/ \(goal) trainingen").foregroundStyle(Theme.text2)
            }
            Meter(value: Double(thisWeek.count), goal: Double(goal))
            HStack {
                ForEach(0..<7, id: \.self) { i in
                    let day = days[i]
                    VStack(spacing: 6) {
                        Text(letters[i]).font(.caption).foregroundStyle(Theme.text2)
                        ZStack {
                            Circle()
                                .fill(trained.contains(day) ? Theme.red : Theme.card2)
                                .frame(width: 28, height: 28)
                            if trained.contains(day) {
                                Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(Color.white)
                            } else if day == Day.today {
                                Circle().stroke(Color.white.opacity(0.7), lineWidth: 1.5).frame(width: 28, height: 28)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            if let last = last {
                Text("Laatste: \(last.name) · \(Day.relative(last.date)) · \(Fmt.duration(last.durationSeconds))")
                    .font(.footnote)
                    .foregroundStyle(Theme.text2)
            }
        }
        .card()
    }

    // MARK: Tegels

    private var weightTile: some View {
        let trend = Store.trend(store.sortedWeights)
        let monthAgo = Day.add(Day.today, days: -30)
        let past = trend.last(where: { $0.date <= monthAgo }) ?? trend.first
        let change: Double? = (past != nil && trend.count > 1) ? (trend.last!.kg - past!.kg) : nil

        return Button { showWeight = true } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text("Gewicht").font(.footnote).foregroundStyle(Theme.text2)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(Fmt.kg(store.currentWeight)).font(.title2.weight(.semibold)).monospacedDigit()
                    Text("kg").foregroundStyle(Theme.text2)
                }
                if let change = change {
                    Text("\(change > 0 ? "+" : "")\(Fmt.kg(change)) kg in 30 dagen")
                        .font(.footnote)
                        .foregroundStyle(isGoodChange(change) ? Color.white : Theme.red)
                } else {
                    Text("Tik om te wegen").font(.footnote).foregroundStyle(Theme.text2)
                }
            }
            .card()
        }
        .buttonStyle(.plain)
    }

    private func isGoodChange(_ delta: Double) -> Bool {
        switch store.data.profile.goal {
        case "lose", "lose-slow": return delta <= 0
        case "gain": return delta >= 0
        default: return abs(delta) < 1
        }
    }

    private var waterTile: some View {
        let ml = store.water(Day.today)
        let goal = store.data.profile.targets.waterMl
        return Button { store.addWater(Day.today, 250) } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text("Water").font(.footnote).foregroundStyle(Theme.text2)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(Fmt.num(ml / 1000, 1)).font(.title2.weight(.semibold)).monospacedDigit()
                    Text("/ \(Fmt.num(goal / 1000, 1)) L").foregroundStyle(Theme.text2)
                }
                Text("Tik: + 1 glas").font(.footnote).foregroundStyle(Theme.text2)
            }
            .card()
        }
        .buttonStyle(.plain)
    }

    // MARK: Gewichtstrend

    private var trendCard: some View {
        let from = Day.add(Day.today, days: -60)
        let weights = store.sortedWeights.filter { $0.date >= from }
        let trend = Store.trend(store.sortedWeights).filter { $0.date >= from }

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Gewicht (trend)").font(.headline)
                Spacer()
                Button("Voortgang") { tab = 3 }.font(.subheadline)
            }
            Chart {
                ForEach(weights) { w in
                    PointMark(x: .value("Datum", Day.date(w.date), unit: .day), y: .value("Weging", w.kg))
                        .foregroundStyle(Color.white.opacity(0.35))
                        .symbolSize(16)
                }
                ForEach(trend) { w in
                    LineMark(x: .value("Datum", Day.date(w.date), unit: .day), y: .value("Trend", w.kg))
                        .foregroundStyle(Theme.red)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .interpolationMethod(.monotone)
                }
            }
            .chartYScale(domain: .automatic(includesZero: false))
            .frame(height: 150)
        }
        .card()
    }
}

/// Calorieën + macro's van een dag.
struct CalorieSummary: View {
    var totals: Nutri
    var targets: Targets

    var body: some View {
        let left = targets.kcal - totals.kcal
        VStack(spacing: 16) {
            HStack(spacing: 20) {
                ZStack {
                    Ring(progress: targets.kcal > 0 ? totals.kcal / targets.kcal : 0)
                    VStack(spacing: 0) {
                        Text(Fmt.num(abs(left))).font(.title2.weight(.bold)).monospacedDigit()
                        Text(left >= 0 ? "kcal over" : "kcal te veel").font(.caption2).foregroundStyle(Theme.text2)
                    }
                }
                .frame(width: 112, height: 112)
                VStack(spacing: 10) {
                    row("Doel", targets.kcal)
                    row("Gegeten", totals.kcal)
                    row(left >= 0 ? "Resterend" : "Boven doel", abs(left))
                }
            }
            HStack(spacing: 14) {
                macro("Eiwit", totals.p, targets.p)
                macro("Koolh.", totals.c, targets.c)
                macro("Vet", totals.f, targets.f)
            }
        }
        .card()
    }

    private func row(_ label: String, _ value: Double) -> some View {
        HStack {
            Text(label).foregroundStyle(Theme.text2)
            Spacer()
            Text(Fmt.num(value)).fontWeight(.semibold).monospacedDigit()
        }
    }

    private func macro(_ label: String, _ value: Double, _ goal: Double) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption).foregroundStyle(Theme.text2)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(Fmt.num(value)).font(.subheadline.weight(.semibold)).monospacedDigit()
                Text("/\(Fmt.num(goal)) g").font(.caption).foregroundStyle(Theme.text2)
            }
            Meter(value: value, goal: goal)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
