import SwiftUI
import UIKit
import UserNotifications

// MARK: - Accentkleur (interface + app-icoon)

enum Accent {
    struct Option: Identifiable, Hashable {
        let key: String
        let name: String
        let r: Double, g: Double, b: Double
        var id: String { key }
        var color: Color { Color(red: r / 255, green: g / 255, blue: b / 255) }
    }

    static let all: [Option] = [
        Option(key: "red", name: "Rood", r: 255, g: 59, b: 48),
        Option(key: "blue", name: "Blauw", r: 10, g: 132, b: 255),
        Option(key: "green", name: "Groen", r: 48, g: 209, b: 88),
        Option(key: "purple", name: "Paars", r: 191, g: 90, b: 242),
        Option(key: "orange", name: "Oranje", r: 255, g: 159, b: 10),
        Option(key: "pink", name: "Roze", r: 255, g: 55, b: 95),
        Option(key: "gold", name: "Goud", r: 255, g: 204, b: 0),
        Option(key: "teal", name: "IJsblauw", r: 100, g: 210, b: 255),
    ]

    /// Huidige kleur; ook in UserDefaults zodat hij direct bij het opstarten klopt.
    static var current: String {
        get { UserDefaults.standard.string(forKey: "accent") ?? "red" }
        set { UserDefaults.standard.set(newValue, forKey: "accent") }
    }

    static func option(_ key: String) -> Option { all.first { $0.key == key } ?? all[0] }

    static var color: Color { option(current).color }

    /// Zet interface-kleur én app-icoon.
    static func apply(_ key: String) {
        current = key
        let iconName: String? = key == "red" ? nil : "AppIcon-\(key)"
        guard UIApplication.shared.supportsAlternateIcons, UIApplication.shared.alternateIconName != iconName else { return }
        UIApplication.shared.setAlternateIconName(iconName) { error in
            if let error = error { print("FitLog: icoon wisselen mislukt: \(error)") }
        }
    }
}

// MARK: - Gym-herinneringen

enum GymReminders {
    /// Originele meldingen; {naam} en {tijd} worden ingevuld.
    static let messages: [(title: String, body: String)] = [
        ("Evolutie roept", "{naam}, stap 4 van 4 wacht op je. Skinny-jij heeft al afscheid genomen."),
        ("Gymtijd", "Je spieren hebben dit bericht zelf getypt. Ze missen je."),
        ("Breaking news", "100 kg voelt zich eenzaam in de gym. Ga hem gezelschap houden."),
        ("Je bank belt", "Niet die in de woonkamer. De bench press. Hij vraagt waar je blijft."),
        ("Plot twist", "Excuses verbranden 0 kcal. Sets wel. Tijd voor de gym, {naam}."),
        ("Shirt-update", "Je T-shirts zitten nog te ruim. Dat lossen we vandaag op."),
        ("Level up beschikbaar", "Je volgende niveau ligt klaar. Alleen jij kunt hem ophalen."),
        ("Je spiegel heeft feedback", "Hij vraagt om een nieuwe versie van jou. Release vandaag om {tijd}."),
        ("Blokweek-proof", "30 minuten trainen = scherper studeren. Wetenschap, geen excuus."),
        ("De dumbbells: \"hallo?\"", "Ze liggen klaar. Ze oordelen niet. Ze wachten gewoon."),
        ("Missie van vandaag", "1 rep meer dan vorige keer. Dat is alles. Go."),
        ("Gains in de wachtrij", "Ze worden pas geleverd als jij komt opdagen, {naam}."),
        ("{naam} vs. de bank", "De bank wint elke keer dat je blijft zitten. Sta op."),
        ("Proteïne: check", "De kip is gaar, de kwark staat koud. Nu nog het ijzer."),
        ("Tijd om breed te worden", "Niemand werd ooit breder van scrollen. Telefoon weg, schoenen aan."),
        ("Gym o'clock", "Toekomstige-jij staat al in double-biceps-pose. Haal hem in."),
        ("Leg day?", "Je weet het antwoord al. Geen ontsnapping."),
        ("Bericht van je 1RM", "Ik ben nog niet verslagen. Kom het maar proberen."),
        ("Rustdag voorbij", "Je spieren zijn hersteld en klaar voor ronde 2. Jij ook?"),
        ("Main character energy", "Vandaag is de montage-scène. Muziek aan, naar de gym."),
    ]

    static let weekdays: [(label: String, weekday: Int)] = [
        ("M", 1), ("D", 2), ("W", 3), ("D", 4), ("V", 5), ("Z", 6), ("Z", 0),
    ]

    static func requestPermission(_ done: @escaping (Bool) -> Void) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { ok, _ in
            DispatchQueue.main.async { done(ok) }
        }
    }

    /// Plant de komende 4 weken in (elke melding een andere tekst). Vandaag wordt overgeslagen als je al trainde.
    static func reschedule(_ data: AppData) {
        let center = UNUserNotificationCenter.current()
        let profile = data.profile
        let trainedToday = data.workouts.contains { $0.date == Day.today }
        center.getPendingNotificationRequests { requests in
            let old = requests.map { $0.identifier }.filter { $0.hasPrefix("gym-") }
            center.removePendingNotificationRequests(withIdentifiers: old)
            guard profile.gymReminders, !profile.gymDays.isEmpty else { return }

            let cal = Calendar.current
            let name = profile.name.trimmingCharacters(in: .whitespaces).isEmpty ? "Kampioen" : profile.name
            let time = String(format: "%02d:%02d", profile.gymHour, profile.gymMinute)
            var pool = messages.shuffled()
            var planned = 0
            for offset in 0..<28 {
                guard let day = cal.date(byAdding: .day, value: offset, to: cal.startOfDay(for: Date())) else { continue }
                guard profile.gymDays.contains(cal.component(.weekday, from: day) - 1) else { continue }
                if offset == 0 && trainedToday { continue }
                var comps = cal.dateComponents([.year, .month, .day], from: day)
                comps.hour = profile.gymHour
                comps.minute = profile.gymMinute
                guard let fire = cal.date(from: comps), fire > Date() else { continue }
                if pool.isEmpty { pool = messages.shuffled() }
                let m = pool.removeLast()
                let content = UNMutableNotificationContent()
                content.title = fill(m.title, name: name, time: time)
                content.body = fill(m.body, name: name, time: time)
                content.sound = .default
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                center.add(UNNotificationRequest(identifier: "gym-\(Day.key(from: day))", content: content, trigger: trigger)) { _ in }
                planned += 1
                if planned >= 40 { break }
            }
        }
    }

    static func sendTest(_ profile: Profile) {
        let name = profile.name.trimmingCharacters(in: .whitespaces).isEmpty ? "Kampioen" : profile.name
        let m = messages.randomElement() ?? messages[0]
        let time = String(format: "%02d:%02d", profile.gymHour, profile.gymMinute)
        let content = UNMutableNotificationContent()
        content.title = fill(m.title, name: name, time: time)
        content.body = fill(m.body, name: name, time: time)
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "gym-test", content: content, trigger: trigger)) { _ in }
    }

    private static func fill(_ text: String, name: String, time: String) -> String {
        text.replacingOccurrences(of: "{naam}", with: name).replacingOccurrences(of: "{tijd}", with: time)
    }
}

// MARK: - Instellingen (in Profiel)

struct PersonalizeSections: View {
    @EnvironmentObject var store: Store
    @State private var denied = false
    @State private var testSent = false

    private var gymTime: Binding<Date> {
        Binding(
            get: {
                var c = DateComponents()
                c.hour = store.data.profile.gymHour
                c.minute = store.data.profile.gymMinute
                return Calendar.current.date(from: c) ?? Date()
            },
            set: { date in
                let c = Calendar.current.dateComponents([.hour, .minute], from: date)
                store.data.profile.gymHour = c.hour ?? 18
                store.data.profile.gymMinute = c.minute ?? 0
                GymReminders.reschedule(store.data)
            }
        )
    }

    private var remindersOn: Binding<Bool> {
        Binding(
            get: { store.data.profile.gymReminders },
            set: { on in
                if on {
                    GymReminders.requestPermission { ok in
                        denied = !ok
                        store.data.profile.gymReminders = ok
                        GymReminders.reschedule(store.data)
                    }
                } else {
                    store.data.profile.gymReminders = false
                    GymReminders.reschedule(store.data)
                }
            }
        )
    }

    var body: some View {
        Section {
            HStack(spacing: 14) {
                Image("Logo-\(store.data.profile.accent)")
                    .resizable()
                    .frame(width: 64, height: 64)
                VStack(alignment: .leading, spacing: 2) {
                    Text("FitLog").font(.headline)
                    Text("Interface en app-icoon in jouw kleur").font(.caption).foregroundStyle(Theme.text2)
                }
            }
            .padding(.vertical, 4)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 14) {
                ForEach(Accent.all) { option in
                    Button {
                        Accent.apply(option.key)
                        store.data.profile.accent = option.key
                    } label: {
                        VStack(spacing: 6) {
                            ZStack {
                                Circle().fill(option.color).frame(width: 40, height: 40)
                                if store.data.profile.accent == option.key {
                                    Circle().stroke(Color.white, lineWidth: 3).frame(width: 48, height: 48)
                                    Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(Color.white)
                                }
                            }
                            .frame(width: 50, height: 50)
                            Text(option.name).font(.caption2).foregroundStyle(Theme.text2)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 6)
        } header: {
            Text("Kleur")
        } footer: {
            Text("iOS vraagt even bevestiging als het app-icoon verandert.")
        }
        .listRowBackground(Theme.card)

        Section {
            Toggle("Herinner me aan de gym", isOn: remindersOn)
            if store.data.profile.gymReminders {
                HStack(spacing: 6) {
                    ForEach(GymReminders.weekdays.indices, id: \.self) { i in
                        let wd = GymReminders.weekdays[i]
                        let on = store.data.profile.gymDays.contains(wd.weekday)
                        Button {
                            if on {
                                store.data.profile.gymDays.removeAll { $0 == wd.weekday }
                            } else {
                                store.data.profile.gymDays.append(wd.weekday)
                            }
                            GymReminders.reschedule(store.data)
                        } label: {
                            Text(wd.label)
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity, minHeight: 38)
                                .foregroundStyle(on ? Color.white : Theme.text2)
                                .background(on ? Theme.red : Theme.card2, in: Circle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
                DatePicker("Tijdstip", selection: gymTime, displayedComponents: .hourAndMinute)
                Button(testSent ? "Test komt over 5 seconden…" : "Stuur een test-melding") {
                    GymReminders.sendTest(store.data.profile)
                    testSent = true
                }
                .disabled(testSent)
            }
        } header: {
            Text("Gym-herinneringen")
        } footer: {
            Text(denied
                 ? "Meldingen staan uit voor FitLog. Zet ze aan via Instellingen › Meldingen › FitLog."
                 : "Kies je gymdagen. Elke melding is anders, en heb je die dag al getraind, dan krijg je er geen.")
        }
        .listRowBackground(Theme.card)
    }
}
