import SwiftUI

struct FoodScreen: View {
    @EnvironmentObject var store: Store
    @State private var date = Day.today
    @State private var addMeal: Meal? = nil
    @State private var scanning = false
    @State private var editing: FoodEntry? = nil

    var body: some View {
        let entries = store.entries(date)
        let yesterday = store.entries(Day.add(date, days: -1))

        NavigationStack {
            List {
                Section {
                    HStack {
                        Button { date = Day.add(date, days: -1) } label: {
                            Image(systemName: "chevron.left").frame(width: 40, height: 40)
                        }
                        Spacer()
                        VStack(spacing: 2) {
                            Text(Day.relative(date)).font(.headline)
                            if date != Day.today {
                                Button("Naar vandaag") { date = Day.today }.font(.caption)
                            }
                        }
                        Spacer()
                        Button { date = Day.add(date, days: 1) } label: {
                            Image(systemName: "chevron.right").frame(width: 40, height: 40)
                        }
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(Color.white)
                }
                .listRowBackground(Color.clear)

                Section {
                    CalorieSummary(totals: store.totals(date), targets: store.data.profile.targets)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                ForEach(Meal.allCases) { meal in
                    let list = entries.filter { $0.meal == meal.rawValue }
                    let kcal = Store.sum(list).kcal
                    let canCopy = list.isEmpty && yesterday.contains { $0.meal == meal.rawValue }
                    let planned = store.plannedMeals(date).filter { $0.meal == meal.rawValue && !store.isLogged($0) }
                    Section {
                        ForEach(list) { entry in
                            Button { editing = entry } label: { EntryRow(entry: entry) }
                                .foregroundStyle(Color.white)
                        }
                        .onDelete { offsets in
                            let ids = offsets.map { list[$0].id }
                            ids.forEach { store.deleteEntry($0) }
                        }
                        ForEach(planned) { pm in
                            PlannedMealRow(meal: pm, showHowTo: false)
                        }
                        Button { addMeal = meal } label: {
                            Label("Toevoegen", systemImage: "plus")
                        }
                        if canCopy {
                            Button { store.copyMeal(meal, from: Day.add(date, days: -1), to: date) } label: {
                                Label("Zelfde als gisteren", systemImage: "doc.on.doc")
                            }
                        }
                    } header: {
                        HStack {
                            Label(meal.label, systemImage: meal.symbol)
                            Spacer()
                            if kcal > 0 { Text("\(Fmt.num(kcal)) kcal").monospacedDigit() }
                        }
                    }
                    .listRowBackground(Theme.card)
                }

                Section("Water") {
                    let ml = store.water(date)
                    let goal = store.data.profile.targets.waterMl
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("\(Fmt.num(ml)) ml").font(.title3.weight(.semibold)).monospacedDigit()
                            Text("/ \(Fmt.num(goal)) ml").foregroundStyle(Theme.text2)
                            Spacer()
                        }
                        Meter(value: ml, goal: goal)
                        HStack(spacing: 8) {
                            Button("− 250") { store.addWater(date, -250) }.buttonStyle(.secondary).disabled(ml <= 0)
                            Button("+ 250 ml") { store.addWater(date, 250) }.buttonStyle(.primary)
                            Button("+ 500") { store.addWater(date, 500) }.buttonStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .listRowBackground(Theme.card)

                Section {
                    Text("Productdata: Open Food Facts (ODbL)").font(.caption).foregroundStyle(Theme.text3)
                }
                .listRowBackground(Color.clear)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle("Voeding")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 16) {
                        NavigationLink { MealPlanView() } label: { Image(systemName: "calendar") }
                            .accessibilityLabel("Weekplanning")
                        NavigationLink { ShoppingView() } label: { Image(systemName: "cart") }
                            .accessibilityLabel("Boodschappenlijst")
                        Button { scanning = true } label: { Image(systemName: "barcode.viewfinder") }
                            .accessibilityLabel("Scan barcode")
                    }
                }
            }
            .safeAreaInset(edge: .bottom) { WorkoutBar() }
            .sheet(item: $addMeal) { meal in AddFoodSheet(meal: meal, date: date) }
            .sheet(isPresented: $scanning) { AddFoodSheet(meal: Meal.current, date: date, startWithScanner: true) }
            .sheet(item: $editing) { entry in EditEntrySheet(entry: entry) }
        }
    }
}

struct EntryRow: View {
    let entry: FoodEntry

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name).lineLimit(1)
                Text(meta).font(.caption).foregroundStyle(Theme.text2).lineLimit(1)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 0) {
                Text(Fmt.num(entry.kcal)).fontWeight(.semibold).monospacedDigit()
                Text("kcal").font(.caption2).foregroundStyle(Theme.text2)
            }
        }
    }

    private var meta: String {
        var parts: [String] = []
        if let g = entry.grams { parts.append("\(Fmt.num(g)) g") }
        parts.append("E \(Fmt.num(entry.p)) · K \(Fmt.num(entry.c)) · V \(Fmt.num(entry.f))")
        return parts.joined(separator: " · ")
    }
}

struct FoodRow: View {
    let food: Food
    var favorite: Bool = false

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(food.name).foregroundStyle(Color.white).lineLimit(1)
                Text(subtitle).font(.caption).foregroundStyle(Theme.text2).lineLimit(1)
            }
            Spacer()
            if favorite {
                Image(systemName: "star.fill").font(.caption).foregroundStyle(Theme.red)
            }
        }
    }

    private var subtitle: String {
        var parts: [String] = []
        if let brand = food.brand, !brand.isEmpty { parts.append(brand) }
        if let s = food.serving {
            parts.append("\(s.label) (\(Fmt.num(s.g)) g) · \(Fmt.num(Store.nutrients(food, grams: s.g).kcal)) kcal")
        } else {
            parts.append("100 g · \(Fmt.num(food.per100.kcal)) kcal")
        }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Toevoegen

enum FoodRoute: Hashable {
    case amount(Food)
    case custom(barcode: String, name: String)
    case quick
    case scan
}

struct AddFoodSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let meal: Meal
    let date: String
    @State private var path: [FoodRoute]
    @State private var query = ""
    @State private var tab = "recent"
    @State private var online: [Food] = []
    @State private var onlineState: OnlineState = .idle

    enum OnlineState: Equatable {
        case idle, loading, done
        case failed(String)
    }

    init(meal: Meal, date: String, startWithScanner: Bool = false) {
        self.meal = meal
        self.date = date
        _path = State(initialValue: startWithScanner ? [.scan] : [])
    }

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespaces) }

    private var browse: [Food] {
        switch tab {
        case "fav": return store.data.favFoods.compactMap { store.food($0) }
        case "eigen": return store.data.foods.values.filter { $0.source == "custom" }.sorted { $0.name < $1.name }
        case "basis": return Library.baseFoods
        default: return store.data.recentFoods.compactMap { store.food($0) }
        }
    }

    private var localResults: [Food] {
        let q = trimmedQuery.lowercased()
        return Array(store.localFoods.filter { ($0.name + " " + ($0.brand ?? "")).lowercased().contains(q) }.prefix(30))
    }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    HStack(spacing: 10) {
                        Button { path.append(.scan) } label: { Label("Scan", systemImage: "barcode.viewfinder") }
                            .buttonStyle(.secondary)
                        Button { path.append(.custom(barcode: "", name: trimmedQuery)) } label: { Label("Eigen", systemImage: "square.and.pencil") }
                            .buttonStyle(.secondary)
                        Button { path.append(.quick) } label: { Label("Snel", systemImage: "bolt.fill") }
                            .buttonStyle(.secondary)
                    }
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                if trimmedQuery.isEmpty {
                    Section {
                        Picker("Lijst", selection: $tab) {
                            Text("Recent").tag("recent")
                            Text("Favorieten").tag("fav")
                            Text("Eigen").tag("eigen")
                            Text("Basis").tag("basis")
                        }
                        .pickerStyle(.segmented)
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())

                    Section {
                        if browse.isEmpty {
                            Text(emptyText).foregroundStyle(Theme.text2)
                        }
                        ForEach(browse) { food in foodLink(food) }
                    }
                    .listRowBackground(Theme.card)
                } else {
                    Section("Op dit toestel") {
                        if localResults.isEmpty {
                            Text("Niets gevonden").foregroundStyle(Theme.text2)
                        }
                        ForEach(localResults) { food in foodLink(food) }
                    }
                    .listRowBackground(Theme.card)

                    Section("Online · Open Food Facts") {
                        switch onlineState {
                        case .idle:
                            Text(trimmedQuery.count < 3 ? "Typ minstens 3 letters om online te zoeken." : "Zoeken…")
                                .foregroundStyle(Theme.text2)
                        case .loading:
                            HStack(spacing: 10) {
                                ProgressView()
                                Text("Zoeken…").foregroundStyle(Theme.text2)
                            }
                        case .done:
                            let ids = Set(localResults.map { $0.id })
                            let results = online.filter { !ids.contains($0.id) }
                            if results.isEmpty {
                                Text("Geen online resultaten.").foregroundStyle(Theme.text2)
                            }
                            ForEach(results) { food in foodLink(food) }
                        case .failed(let text):
                            Text(text).foregroundStyle(Theme.text2)
                        }
                    }
                    .listRowBackground(Theme.card)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Zoek product of merk")
            .navigationTitle(meal.label)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Sluit") { dismiss() } }
            }
            .task(id: query) { await searchOnline() }
            .onAppear {
                if store.data.recentFoods.isEmpty && tab == "recent" { tab = "basis" }
            }
            .navigationDestination(for: FoodRoute.self) { route in
                switch route {
                case .amount(let food):
                    AmountView(food: food, meal: meal, date: date, entry: nil) { dismiss() }
                case .custom(let barcode, let name):
                    CustomFoodView(barcode: barcode, initialName: name) { food in
                        path.append(.amount(food))
                    }
                case .quick:
                    QuickAddView(meal: meal, date: date, entry: nil) { dismiss() }
                case .scan:
                    ScannerView { next in
                        if !path.isEmpty { path.removeLast() }
                        path.append(next)
                    }
                }
            }
        }
    }

    private var emptyText: String {
        switch tab {
        case "fav": return "Tik op de ster bij een product om het als favoriet te bewaren."
        case "eigen": return "Nog geen eigen producten."
        default: return "Nog niets toegevoegd."
        }
    }

    private func foodLink(_ food: Food) -> some View {
        NavigationLink(value: FoodRoute.amount(food)) {
            FoodRow(food: food, favorite: store.data.favFoods.contains(food.id))
        }
    }

    private func searchOnline() async {
        let q = trimmedQuery
        guard q.count >= 3 else {
            onlineState = .idle
            online = []
            return
        }
        do {
            try await Task.sleep(nanoseconds: 450_000_000) // even wachten tot je klaar bent met typen
        } catch {
            return
        }
        onlineState = .loading
        do {
            let results = try await OpenFoodFacts.search(q)
            if Task.isCancelled { return }
            online = results
            onlineState = .done
        } catch {
            if Task.isCancelled { return }
            onlineState = .failed("Online zoeken lukt nu niet. Controleer je internet of scan de barcode.")
        }
    }
}

// MARK: - Hoeveelheid

struct GramChip: Hashable {
    let label: String
    let grams: Double
}

struct AmountView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let food: Food
    let date: String
    let entry: FoodEntry?
    var onDone: () -> Void
    @State private var grams: Double?
    @State private var meal: Meal
    @State private var addedToList: String? = nil

    init(food: Food, meal: Meal, date: String, entry: FoodEntry?, onDone: @escaping () -> Void) {
        self.food = food
        self.date = date
        self.entry = entry
        self.onDone = onDone
        _grams = State(initialValue: entry?.grams ?? food.serving?.g ?? 100)
        _meal = State(initialValue: entry.flatMap { Meal(rawValue: $0.meal) } ?? meal)
    }

    private var subtitle: String {
        let perHundred = "\(Fmt.num(food.per100.kcal)) kcal per 100 g"
        if let brand = food.brand, !brand.isEmpty { return brand + " · " + perHundred }
        return perHundred
    }

    private var chips: [GramChip] {
        var list: [GramChip] = []
        if let s = food.serving {
            list.append(GramChip(label: "\(s.label) · \(Fmt.num(s.g)) g", grams: s.g))
            list.append(GramChip(label: "2× · \(Fmt.num(s.g * 2)) g", grams: s.g * 2))
        }
        for g in [50.0, 100, 150, 200] where !list.contains(where: { $0.grams == g }) {
            list.append(GramChip(label: "\(Fmt.num(g)) g", grams: g))
        }
        return list
    }

    var body: some View {
        let n = Store.nutrients(food, grams: grams ?? 0)
        Form {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(food.name).font(.title3.weight(.semibold))
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(Theme.text2)
                }
            }
            .listRowBackground(Theme.card)

            Section("Hoeveelheid") {
                HStack {
                    NumberField(value: $grams, placeholder: "100", decimal: true, alignment: .leading)
                        .font(.title3.weight(.semibold))
                    Text("gram").foregroundStyle(Theme.text2)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(chips, id: \.self) { chip in
                            let selected = (grams ?? 0) == chip.grams
                            Button { grams = chip.grams } label: {
                                Text(chip.label)
                                    .font(.subheadline)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .foregroundStyle(selected ? Color.black : Color.white)
                                    .background(selected ? Color.white : Theme.card2, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .listRowBackground(Theme.card)

            Section {
                HStack {
                    nutrient(Fmt.num(n.kcal), "kcal")
                    nutrient(Fmt.num(n.p, 1), "eiwit (g)")
                    nutrient(Fmt.num(n.c, 1), "koolh. (g)")
                    nutrient(Fmt.num(n.f, 1), "vet (g)")
                }
            }
            .listRowBackground(Theme.card)

            Section("Maaltijd") {
                Picker("Maaltijd", selection: $meal) {
                    ForEach(Meal.allCases) { m in Text(m.label).tag(m) }
                }
                .pickerStyle(.segmented)
            }
            .listRowBackground(Theme.card)

            Section {
                Button(entry == nil ? "Voeg toe" : "Bewaar") { save() }
                    .buttonStyle(.primary)
                    .disabled((grams ?? 0) <= 0)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())

            Section {
                Button {
                    addedToList = store.addToShopping(food) ? "Op je boodschappenlijst gezet" : "Staat al op je boodschappenlijst"
                } label: {
                    Label(addedToList ?? "Op boodschappenlijst", systemImage: addedToList == nil ? "cart.badge.plus" : "checkmark")
                }
            }
            .listRowBackground(Theme.card)

            if let entry = entry {
                Section {
                    Button("Verwijderen", role: .destructive) {
                        store.deleteEntry(entry.id)
                        onDone()
                    }
                }
                .listRowBackground(Theme.card)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.bg)
        .navigationTitle(entry == nil ? "Hoeveelheid" : "Bewerken")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { store.toggleFav(food) } label: {
                    Image(systemName: store.data.favFoods.contains(food.id) ? "star.fill" : "star")
                }
                .accessibilityLabel("Favoriet")
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Gereed") { hideKeyboard() }
            }
        }
    }

    private func nutrient(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.headline).monospacedDigit()
            Text(label).font(.caption2).foregroundStyle(Theme.text2)
        }
        .frame(maxWidth: .infinity)
    }

    private func save() {
        guard let g = grams, g > 0 else { return }
        if let entry = entry {
            store.updateEntry(entry.id, food: food, grams: g, meal: meal)
        } else {
            store.addEntry(food: food, grams: g, meal: meal, date: date)
        }
        onDone()
    }
}

// MARK: - Bewerken van een regel

struct EditEntrySheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let entry: FoodEntry

    var body: some View {
        NavigationStack {
            if let id = entry.foodId, let food = store.food(id) {
                AmountView(food: food, meal: Meal(rawValue: entry.meal) ?? .snack, date: entry.date, entry: entry) { dismiss() }
            } else {
                QuickAddView(meal: Meal(rawValue: entry.meal) ?? .snack, date: entry.date, entry: entry) { dismiss() }
            }
        }
    }
}

// MARK: - Eigen product

struct CustomFoodView: View {
    @EnvironmentObject var store: Store
    let barcode: String
    let initialName: String
    var onSaved: (Food) -> Void
    @State private var name = ""
    @State private var brand = ""
    @State private var code = ""
    @State private var kcal: Double? = nil
    @State private var protein: Double? = nil
    @State private var carbs: Double? = nil
    @State private var fat: Double? = nil
    @State private var servingLabel = ""
    @State private var servingGrams: Double? = nil
    @State private var loaded = false

    var body: some View {
        Form {
            if !barcode.isEmpty {
                Section {
                    Text("Barcode \(barcode) staat nog niet in Open Food Facts. Neem de waarden over van het etiket.")
                        .font(.footnote)
                        .foregroundStyle(Theme.text2)
                }
                .listRowBackground(Theme.card)
            }
            Section("Product") {
                TextField("Naam", text: $name)
                TextField("Merk (optioneel)", text: $brand)
                TextField("Barcode (optioneel)", text: $code).keyboardType(.numberPad)
            }
            .listRowBackground(Theme.card)
            Section("Per 100 gram (zie etiket)") {
                field("Energie", "kcal", $kcal)
                field("Eiwit", "g", $protein)
                field("Koolhydraten", "g", $carbs)
                field("Vet", "g", $fat)
            }
            .listRowBackground(Theme.card)
            Section("Portie (optioneel)") {
                TextField("Omschrijving, bijv. 1 stuk", text: $servingLabel)
                field("Gewicht", "g", $servingGrams)
            }
            .listRowBackground(Theme.card)
        }
        .scrollContentBackground(.hidden)
        .background(Theme.bg)
        .navigationTitle("Eigen product")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !loaded else { return }
            loaded = true
            name = initialName
            code = barcode
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Bewaar") { save() }
                    .fontWeight(.semibold)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || kcal == nil)
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Gereed") { hideKeyboard() }
            }
        }
    }

    private func field(_ label: String, _ unit: String, _ value: Binding<Double?>) -> some View {
        HStack {
            Text(label)
            Spacer()
            NumberField(value: value, placeholder: "0", decimal: true, alignment: .trailing)
                .frame(width: 90)
            Text(unit).foregroundStyle(Theme.text2).frame(width: 34, alignment: .leading)
        }
    }

    private func save() {
        guard let kcal = kcal else { return }
        var serving: Serving? = nil
        if let g = servingGrams, g > 0 {
            let label = servingLabel.trimmingCharacters(in: .whitespaces)
            serving = Serving(label: label.isEmpty ? "1 portie" : label, g: g)
        }
        let food = Food(
            id: "custom:" + UUID().uuidString,
            name: name.trimmingCharacters(in: .whitespaces),
            brand: brand.isEmpty ? nil : brand,
            barcode: code.filter { $0.isNumber },
            per100: Per100(kcal: kcal.rounded(), p: protein ?? 0, c: carbs ?? 0, f: fat ?? 0),
            serving: serving,
            source: "custom"
        )
        store.saveFood(food)
        onSaved(food)
    }
}

// MARK: - Snel toevoegen

struct QuickAddView: View {
    @EnvironmentObject var store: Store
    let meal: Meal
    let date: String
    let entry: FoodEntry?
    var onDone: () -> Void
    @State private var name = ""
    @State private var kcal: Double? = nil
    @State private var protein: Double? = nil
    @State private var carbs: Double? = nil
    @State private var fat: Double? = nil
    @State private var loaded = false

    var body: some View {
        Form {
            Section("Omschrijving") {
                TextField("Bijv. Lunch op het werk", text: $name)
            }
            .listRowBackground(Theme.card)
            Section("Voedingswaarden") {
                row("Energie", "kcal", $kcal)
                row("Eiwit", "g", $protein)
                row("Koolhydraten", "g", $carbs)
                row("Vet", "g", $fat)
            }
            .listRowBackground(Theme.card)
            if let entry = entry {
                Section {
                    Button("Verwijderen", role: .destructive) {
                        store.deleteEntry(entry.id)
                        onDone()
                    }
                }
                .listRowBackground(Theme.card)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.bg)
        .navigationTitle(entry == nil ? "Snel toevoegen" : "Bewerken")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !loaded, let e = entry else { return }
            loaded = true
            name = e.name
            kcal = e.kcal
            protein = e.p
            carbs = e.c
            fat = e.f
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Bewaar") {
                    guard let kcal = kcal else { return }
                    let title = name.trimmingCharacters(in: .whitespaces)
                    store.saveQuick(id: entry?.id, name: title.isEmpty ? "Snel toegevoegd" : title, kcal: kcal,
                                    p: protein ?? 0, c: carbs ?? 0, f: fat ?? 0,
                                    meal: entry.flatMap { Meal(rawValue: $0.meal) } ?? meal, date: date)
                    onDone()
                }
                .fontWeight(.semibold)
                .disabled(kcal == nil)
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Gereed") { hideKeyboard() }
            }
        }
    }

    private func row(_ label: String, _ unit: String, _ value: Binding<Double?>) -> some View {
        HStack {
            Text(label)
            Spacer()
            NumberField(value: value, placeholder: "0", decimal: true, alignment: .trailing)
                .frame(width: 90)
            Text(unit).foregroundStyle(Theme.text2).frame(width: 34, alignment: .leading)
        }
    }
}
