import Foundation
import UIKit
import UserNotifications
import AudioToolbox

/// Rusttimer tussen sets. Stuurt ook een melding als de app op de achtergrond staat.
final class RestTimer: ObservableObject {
    @Published private(set) var end: Date? = nil
    @Published private(set) var now = Date()
    private var timer: Timer?

    var isRunning: Bool { end != nil }
    var remaining: Double {
        guard let end = end else { return 0 }
        return max(0, end.timeIntervalSince(now))
    }

    func start(_ seconds: Int) {
        guard seconds > 0 else { return }
        now = Date()
        end = now.addingTimeInterval(Double(seconds))
        scheduleNotification()
        startTicking()
    }

    func adjust(_ delta: Double) {
        guard let current = end else { return }
        let newEnd = current.addingTimeInterval(delta)
        if newEnd <= Date() {
            stop()
            return
        }
        end = newEnd
        now = Date()
        scheduleNotification()
    }

    func stop() {
        end = nil
        timer?.invalidate()
        timer = nil
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["rest"])
    }

    private func startTicking() {
        timer?.invalidate()
        let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func tick() {
        now = Date()
        if let end = end, now >= end {
            stop()
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            AudioServicesPlaySystemSound(1005)
        }
    }

    private func scheduleNotification() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["rest"])
        guard let end = end else { return }
        let content = UNMutableNotificationContent()
        content.title = "Rust voorbij"
        content.body = "Tijd voor je volgende set."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, end.timeIntervalSinceNow), repeats: false)
        center.add(UNNotificationRequest(identifier: "rest", content: content, trigger: trigger)) { _ in }
    }

    static func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }
}
