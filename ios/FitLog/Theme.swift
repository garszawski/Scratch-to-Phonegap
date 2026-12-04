import SwiftUI
import UIKit

// MARK: - Kleuren: donkergrijs, rood, wit

enum Theme {
    static let bg = Color(red: 0.110, green: 0.110, blue: 0.118)     // #1C1C1E
    static let card = Color(red: 0.173, green: 0.173, blue: 0.180)   // #2C2C2E
    static let card2 = Color(red: 0.227, green: 0.227, blue: 0.235)  // #3A3A3C
    /// Accentkleur (instelbaar bij Profiel › Kleur; standaard rood #FF3B30).
    static var red: Color { Accent.color }
    static let text = Color.white
    static let text2 = Color.white.opacity(0.62)
    static let text3 = Color.white.opacity(0.38)
}

enum Appearance {
    static func apply() {
        let bg = UIColor(red: 0.110, green: 0.110, blue: 0.118, alpha: 1)

        let nav = UINavigationBarAppearance()
        nav.configureWithOpaqueBackground()
        nav.backgroundColor = bg
        nav.shadowColor = .clear
        nav.titleTextAttributes = [.foregroundColor: UIColor.white]
        nav.largeTitleTextAttributes = [.foregroundColor: UIColor.white]
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav

        let tab = UITabBarAppearance()
        tab.configureWithOpaqueBackground()
        tab.backgroundColor = bg
        let item = UITabBarItemAppearance()
        let dim = UIColor.white.withAlphaComponent(0.45)
        item.normal.iconColor = dim
        item.normal.titleTextAttributes = [.foregroundColor: dim]
        item.selected.iconColor = .white
        item.selected.titleTextAttributes = [.foregroundColor: UIColor.white]
        tab.stackedLayoutAppearance = item
        tab.inlineLayoutAppearance = item
        tab.compactInlineLayoutAppearance = item
        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab
    }
}

// MARK: - Datums als "JJJJ-MM-DD" (lokale tijd)

enum Day {
    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.locale = Locale(identifier: "nl_NL")
        c.firstWeekday = 2
        return c
    }()

    private static let keyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone.current
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private static func formatter(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "nl_NL")
        f.dateFormat = format
        return f
    }
    private static let longFormatter = formatter("EEEE d MMMM")
    private static let shortFormatter = formatter("d MMM")
    private static let weekdayFormatter = formatter("EEEE")
    private static let yearFormatter = formatter("d MMM yyyy")

    static var today: String { key(from: Date()) }

    static func key(from date: Date) -> String { keyFormatter.string(from: date) }

    static func date(_ key: String) -> Date { keyFormatter.date(from: key) ?? Date() }

    static func add(_ key: String, days: Int) -> String {
        let d = calendar.date(byAdding: .day, value: days, to: date(key)) ?? date(key)
        return self.key(from: d)
    }

    static func between(_ a: String, _ b: String) -> Int {
        calendar.dateComponents([.day], from: date(a), to: date(b)).day ?? 0
    }

    /// Maandag van de week waarin de datum valt.
    static func weekStart(_ key: String) -> String {
        let weekday = calendar.component(.weekday, from: date(key)) // zo = 1 … za = 7
        let offset = (weekday + 5) % 7
        return add(key, days: -offset)
    }

    static func long(_ key: String) -> String { longFormatter.string(from: date(key)) }
    static func short(_ key: String) -> String { shortFormatter.string(from: date(key)).replacingOccurrences(of: ".", with: "") }

    static func relative(_ key: String) -> String {
        let diff = between(key, today)
        switch diff {
        case 0: return "Vandaag"
        case 1: return "Gisteren"
        case -1: return "Morgen"
        case 2...6: return weekdayFormatter.string(from: date(key)).capitalized
        default:
            let sameYear = calendar.component(.year, from: date(key)) == calendar.component(.year, from: Date())
            return (sameYear ? shortFormatter : yearFormatter).string(from: date(key)).replacingOccurrences(of: ".", with: "")
        }
    }
}

// MARK: - Getallen

enum Fmt {
    private static let nl = Locale(identifier: "nl_NL")

    static func num(_ value: Double, _ digits: Int = 0) -> String {
        guard value.isFinite else { return "–" }
        return value.formatted(.number.precision(.fractionLength(0...digits)).locale(nl))
    }
    static func kg(_ value: Double) -> String { num((value * 10).rounded() / 10, 1) }
    static func compact(_ value: Double) -> String {
        abs(value) >= 10_000 ? num(value / 1000, 1) + "K" : num(value)
    }
    static func clock(_ seconds: Double) -> String {
        let s = max(0, Int(seconds.rounded()))
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
    }
    static func duration(_ seconds: Double) -> String {
        let total = max(0, Int((seconds / 60).rounded()))
        let h = total / 60, m = total % 60
        return h > 0 ? "\(h) u \(m) min" : "\(m) min"
    }
    /// Leest invoer met komma of punt.
    static func parse(_ text: String) -> Double? {
        let t = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard !t.isEmpty, let v = Double(t), v.isFinite else { return nil }
        return v
    }
    /// Voor in een invoerveld: 80 / 62,5
    static func input(_ value: Double?) -> String {
        guard let v = value else { return "" }
        if v == v.rounded() && abs(v) < 1e9 { return String(Int(v)) }
        return String(format: "%g", v).replacingOccurrences(of: ".", with: ",")
    }
}

// MARK: - Bouwstenen

struct CardModifier: ViewModifier {
    var padding: CGFloat = 16
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

extension View {
    func card(padding: CGFloat = 16) -> some View { modifier(CardModifier(padding: padding)) }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Theme.red.opacity(configuration.isPressed ? 0.7 : 1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(Theme.card2.opacity(configuration.isPressed ? 0.6 : 1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
}
extension ButtonStyle where Self == SecondaryButtonStyle {
    static var secondary: SecondaryButtonStyle { SecondaryButtonStyle() }
}

/// Ring zoals in Apple Fitness: rood op donkergrijs.
struct Ring: View {
    var progress: Double
    var lineWidth: CGFloat = 12

    var body: some View {
        ZStack {
            Circle().stroke(Theme.card2, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(1, max(0, progress)))
                .stroke(Theme.red, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.4), value: progress)
        }
    }
}

/// Dunne voortgangsbalk.
struct Meter: View {
    var value: Double
    var goal: Double
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.card2)
                Capsule()
                    .fill(Theme.red)
                    .frame(width: geo.size.width * (goal > 0 ? min(1, max(0, value / goal)) : 0))
            }
        }
        .frame(height: height)
    }
}

struct StatTile: View {
    var label: String
    var value: String
    var unit: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.footnote).foregroundStyle(Theme.text2)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value).font(.title2.weight(.semibold)).monospacedDigit()
                if !unit.isEmpty { Text(unit).font(.subheadline).foregroundStyle(Theme.text2) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct SectionLabel: View {
    var text: String
    var body: some View {
        Text(text.uppercased())
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Theme.text2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 14)
            .padding(.horizontal, 4)
    }
}

/// Invoerveld voor getallen (komma of punt), houdt zelf de tekst bij zodat "62," niet verspringt.
struct NumberField: View {
    @Binding var value: Double?
    var placeholder: String = ""
    var decimal: Bool = true
    var alignment: TextAlignment = .center
    @State private var text: String = ""

    var body: some View {
        TextField("", text: $text, prompt: Text(placeholder).foregroundColor(Theme.text3))
            .keyboardType(decimal ? .decimalPad : .numberPad)
            .multilineTextAlignment(alignment)
            .monospacedDigit()
            .onAppear { text = Fmt.input(value) }
            .onChange(of: text) { _, newText in
                let parsed = Fmt.parse(newText)
                if parsed != value { value = parsed }
            }
            .onChange(of: value) { _, newValue in
                if Fmt.parse(text) != newValue { text = Fmt.input(newValue) }
            }
    }
}

/// Toetsenbord sluiten (handig bij het cijfertoetsenbord zonder Enter-toets).
func hideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}
