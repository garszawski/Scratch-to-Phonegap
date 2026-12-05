import SwiftUI

// MARK: - Boodschappenlijst ("body is made in the kitchen")
// Lijst per afdeling, afvinken in de winkel, delen als tekst.
// Weekpakketten (eiwitrijk / blok- of examenweek / budget) schalen mee met je eiwitdoel.

struct ShoppingPack: Identifiable {
    let id: String
    let name: String
    let hint: String
    let items: (Double) -> [(name: String, amount: String, category: String)]
}

enum Shopping {
    static let categories = ["Vlees, vis & eiwit", "Zuivel & eieren", "Groente & fruit", "Brood, granen & pasta", "Snel & makkelijk", "Overig"]

    private static let categoryByFood: [String: [String]] = [
        "Vlees, vis & eiwit": ["kipfilet-rauw", "kipfilet-bereid", "gehakt-mager", "gehakt-hoh", "zalm", "tonijn", "ham", "kipbeleg", "tofu", "kidneybonen", "linzen", "whey"],
        "Zuivel & eieren": ["ei", "halfvolle-melk", "magere-kwark", "skyr", "yoghurt", "kaas-48", "kaas-30", "roomboter"],
        "Groente & fruit": ["banaan", "appel", "sinaasappel", "blauwe-bessen", "aardbeien", "avocado", "broccoli", "spinazie", "tomaat", "komkommer", "paprika", "wortel", "aardappel", "zoete-aardappel"],
        "Brood, granen & pasta": ["havermout", "muesli", "cornflakes", "volkorenbrood", "bruinbrood", "witbrood", "rijstwafel", "rijst-wit", "rijst-zv", "pasta", "pasta-vk"],
    ]

    static func category(forFood foodId: String?) -> String {
        guard let foodId = foodId else { return "Overig" }
        let id = foodId.hasPrefix("basis:") ? String(foodId.dropFirst(6)) : foodId
        for (cat, ids) in categoryByFood where ids.contains(id) { return cat }
        return "Overig"
    }

    private static func ceilTo(_ v: Double, _ step: Double) -> Double { max(step, (v / step).rounded(.up) * step) }
    private static func kg(_ grams: Double) -> String {
        grams >= 1000 ? "\(Fmt.num(grams / 1000, 1)) kg" : "\(Fmt.num(grams)) g"
    }

    /// ± 60 % van je weekeiwit komt uit de eiwitbronnen in het pakket.
    static let packs: [ShoppingPack] = [
        ShoppingPack(id: "eiwit", name: "Eiwitrijke week", hint: "Zelf koken, alles voor een week") { p in
            let w = p * 7 * 0.6
            return [
                ("Kipfilet", kg(ceilTo(w * 0.4 / 23.5 * 100, 100)), "Vlees, vis & eiwit"),
                ("Magere kwark", "\(Fmt.num(ceilTo(w * 0.3 / 10 * 100, 500) / 500)) × 500 g", "Zuivel & eieren"),
                ("Eieren", "\(Fmt.num(ceilTo(w * 0.15 / 6.9, 6))) stuks", "Zuivel & eieren"),
                ("Tonijn in water", "\(Fmt.num((w * 0.15 / 30).rounded(.up))) blikjes", "Vlees, vis & eiwit"),
                ("Havermout", "500 g", "Brood, granen & pasta"),
                ("Zilvervliesrijst", "1 kg", "Brood, granen & pasta"),
                ("Volkorenpasta", "500 g", "Brood, granen & pasta"),
                ("Broccoli", "1 kg", "Groente & fruit"),
                ("Spinazie", "600 g", "Groente & fruit"),
                ("Paprika", "4 stuks", "Groente & fruit"),
                ("Bananen", "7 stuks", "Groente & fruit"),
                ("Blauwe bessen", "2 bakjes", "Groente & fruit"),
            ]
        },
        ShoppingPack(id: "blok", name: "Blok- of examenweek", hint: "Snel & makkelijk: max. 5 minuten per maaltijd") { p in
            let w = p * 7 * 0.6
            return [
                ("Skyr naturel", "\(Fmt.num(ceilTo(w * 0.3 / 11 * 100, 450) / 450)) × 450 g", "Zuivel & eieren"),
                ("Kipreepjes (gegaard, koelvak)", kg(ceilTo(w * 0.3 / 24 * 100, 200)), "Snel & makkelijk"),
                ("Eieren (om te koken voor de hele week)", "\(Fmt.num(ceilTo(w * 0.15 / 6.9, 6))) stuks", "Zuivel & eieren"),
                ("Tonijn in water", "\(Fmt.num((w * 0.15 / 30).rounded(.up))) blikjes", "Vlees, vis & eiwit"),
                ("Whey proteïne (shake)", "1 zak", "Snel & makkelijk"),
                ("Magnetronrijst (zilvervlies)", "5 zakjes", "Snel & makkelijk"),
                ("Volkoren wraps", "2 pakken", "Brood, granen & pasta"),
                ("Havermout (overnight oats)", "500 g", "Brood, granen & pasta"),
                ("Diepvries wokgroente", "2 zakken", "Snel & makkelijk"),
                ("Voorgesneden salade", "3 zakken", "Groente & fruit"),
                ("Bananen", "7 stuks", "Groente & fruit"),
                ("Notenmix (ongezouten)", "200 g", "Snel & makkelijk"),
                ("Rijstwafels", "1 pak", "Brood, granen & pasta"),
            ]
        },
        ShoppingPack(id: "budget", name: "Budgetweek", hint: "Goedkope eiwitbronnen, toch genoeg eiwit") { p in
            let w = p * 7 * 0.6
            return [
                ("Eieren", "\(Fmt.num(ceilTo(w * 0.25 / 6.9, 10))) stuks", "Zuivel & eieren"),
                ("Magere kwark (huismerk)", "\(Fmt.num(ceilTo(w * 0.35 / 10 * 100, 500) / 500)) × 500 g", "Zuivel & eieren"),
                ("Kipdijfilet of kipfilet (grootverpakking)", kg(ceilTo(w * 0.25 / 22 * 100, 250)), "Vlees, vis & eiwit"),
                ("Linzen of kidneybonen (blik)", "\(Fmt.num((w * 0.15 / 9).rounded(.up))) blikken", "Vlees, vis & eiwit"),
                ("Havermout (huismerk)", "1 kg", "Brood, granen & pasta"),
                ("Witte rijst", "1 kg", "Brood, granen & pasta"),
                ("Aardappelen", "2,5 kg", "Groente & fruit"),
                ("Diepvriesspinazie", "1 zak", "Groente & fruit"),
                ("Wortels", "1 kg", "Groente & fruit"),
                ("Bananen", "7 stuks", "Groente & fruit"),
            ]
        },
    ]
}

extension Store {
    /// Voegt toe, of werkt de hoeveelheid bij als het product al (niet afgevinkt) op de lijst staat.
    @discardableResult
    func addShopping(_ name: String, amount: String = "", category: String = "Overig", foodId: String? = nil, smart: Bool = false) -> Bool {
        let clean = name.trimmingCharacters(in: .whitespaces)
        guard !clean.isEmpty else { return false }
        if let i = data.shopping.firstIndex(where: { !$0.checked && $0.name.lowercased() == clean.lowercased() }) {
            if !amount.isEmpty { data.shopping[i].amount = amount }
            return false
        }
        data.shopping.append(ShoppingItem(name: clean, amount: amount, category: category, foodId: foodId, smart: smart))
        return true
    }

    @discardableResult
    func addToShopping(_ food: Food) -> Bool {
        let name = (food.brand?.isEmpty == false) ? "\(food.name) (\(food.brand!))" : food.name
        return addShopping(name, category: Shopping.category(forFood: food.id), foodId: food.id)
    }

    func addPack(_ pack: ShoppingPack) -> Int {
        let protein = data.profile.targets.p > 0 ? data.profile.targets.p : 120
        return pack.items(protein).filter { addShopping($0.name, amount: $0.amount, category: $0.category) }.count
    }

    func addFrequentFoods() -> Int {
        let from = Day.add(Day.today, days: -14)
        var counts: [String: Int] = [:]
        for e in data.foodLog where e.date >= from {
            if let id = e.foodId { counts[id, default: 0] += 1 }
        }
        let top = counts.sorted { $0.value > $1.value }.prefix(12).map { $0.key }
        return top.compactMap { food($0) }.filter { addToShopping($0) }.count
    }

    var shoppingText: String {
        var lines = ["Boodschappenlijst (FitLog)", ""]
        for cat in Shopping.categories {
            let items = data.shopping.filter { $0.category == cat && !$0.checked }
            guard !items.isEmpty else { continue }
            lines.append(cat.uppercased())
            for i in items { lines.append("- \(i.name)" + (i.amount.isEmpty ? "" : " (\(i.amount))")) }
            lines.append("")
        }
        return lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct ShoppingView: View {
    @EnvironmentObject var store: Store
    @State private var newItem = ""
    @State private var message: String? = nil
    @State private var confirmClear = false

    var body: some View {
        List {
            Section {
                HStack {
                    TextField("Product toevoegen…", text: $newItem)
                        .submitLabel(.done)
                        .onSubmit(add)
                    Button(action: add) {
                        Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(Theme.red)
                    }
                    .buttonStyle(.borderless)
                    .disabled(newItem.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .listRowBackground(Theme.card)

            Section {
                NavigationLink {
                    SmartShoppingView()
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "sparkles").font(.title3).foregroundStyle(Theme.red)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Slimme weeklijst met Claude").font(.body.weight(.semibold)).foregroundStyle(Color.white)
                            Text("Folders van deze week · max. €\(Fmt.num(SmartListSettings.load().budget)) · elke week anders")
                                .font(.caption)
                                .foregroundStyle(Theme.text2)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
            .listRowBackground(Theme.card)

            Section("Snel vullen") {
                ForEach(Shopping.packs) { pack in
                    Button {
                        let n = store.addPack(pack)
                        message = "\(pack.name): \(n) nieuwe producten"
                    } label: {
                        packRow(pack.name, pack.hint)
                    }
                }
                Button {
                    let n = store.addFrequentFoods()
                    message = n > 0 ? "\(n) producten die je vaak eet toegevoegd" : "Log eerst een paar dagen je eten"
                } label: {
                    packRow("Wat ik vaak eet", "Top-producten uit je voedingsdagboek (14 dagen)")
                }
            }
            .listRowBackground(Theme.card)

            ForEach(Shopping.categories, id: \.self) { cat in
                let items = store.data.shopping
                    .filter { ($0.category.isEmpty ? "Overig" : $0.category) == cat }
                    .sorted { !$0.checked && $1.checked }
                if !items.isEmpty {
                    Section(cat) {
                        ForEach(items) { item in
                            Button { toggle(item) } label: { itemRow(item) }
                        }
                        .onDelete { offsets in
                            let ids = offsets.map { items[$0].id }
                            store.data.shopping.removeAll { ids.contains($0.id) }
                        }
                    }
                    .listRowBackground(Theme.card)
                }
            }

            if store.data.shopping.isEmpty {
                Section {
                    Text("Je lijst is leeg. Kies hierboven een weekpakket of typ een product.")
                        .foregroundStyle(Theme.text2)
                }
                .listRowBackground(Theme.card)
            } else {
                Section {
                    Button("Afgevinkte producten wissen") {
                        store.data.shopping.removeAll { $0.checked }
                    }
                    .disabled(!store.data.shopping.contains { $0.checked })
                    Button("Hele lijst wissen", role: .destructive) { confirmClear = true }
                }
                .listRowBackground(Theme.card)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.bg)
        .navigationTitle("Boodschappen")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: store.shoppingText) {
                    Image(systemName: "square.and.arrow.up")
                }
                .disabled(store.data.shopping.allSatisfy { $0.checked })
            }
        }
        .overlay(alignment: .top) {
            if let message = message {
                Text(message)
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color.black, in: Capsule())
                    .padding(.top, 8)
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { self.message = nil }
                    }
            }
        }
        .animation(.easeInOut, value: message)
        .confirmationDialog("Hele boodschappenlijst wissen?", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("Wissen", role: .destructive) { store.data.shopping.removeAll() }
            Button("Annuleer", role: .cancel) {}
        }
    }

    private func add() {
        if store.addShopping(newItem) { newItem = "" } else { newItem = "" }
    }

    private func toggle(_ item: ShoppingItem) {
        if let i = store.data.shopping.firstIndex(where: { $0.id == item.id }) {
            store.data.shopping[i].checked.toggle()
        }
    }

    private func packRow(_ title: String, _ hint: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold)).foregroundStyle(Color.white)
                Text(hint).font(.caption).foregroundStyle(Theme.text2)
            }
            Spacer()
            Image(systemName: "plus").foregroundStyle(Color.white)
        }
        .padding(.vertical, 2)
    }

    private func itemRow(_ item: ShoppingItem) -> some View {
        HStack(spacing: 12) {
            Image(systemName: item.checked ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(item.checked ? Theme.red : Theme.text3)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .strikethrough(item.checked)
                    .foregroundStyle(item.checked ? Theme.text3 : Color.white)
                if !item.amount.isEmpty {
                    Text(item.amount).font(.caption).foregroundStyle(Theme.text2)
                }
            }
            Spacer()
        }
    }
}
