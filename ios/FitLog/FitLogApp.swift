import SwiftUI
import UIKit
import UserNotifications

/// Vangt twee dingen op die SwiftUI zelf niet doet:
/// - iOS wekt de app als het weekmenu van Claude op de achtergrond binnen is (achtergrond-URLSession);
/// - tik op een melding over je weekmenu of een maaltijd → weekplanning openen.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        SmartPlanner.shared.reconnect()
        return true
    }

    func application(_ application: UIApplication, handleEventsForBackgroundURLSession identifier: String,
                     completionHandler: @escaping () -> Void) {
        if identifier == SmartPlanner.sessionId {
            SmartPlanner.shared.backgroundCompletion = completionHandler
            SmartPlanner.shared.reconnect()
        } else {
            completionHandler()
        }
    }

    /// Meldingen ook tonen als de app open is.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let id = response.notification.request.identifier
        if id == "smartplan-done" || id.hasPrefix("meal-") {
            Store.shared.showMealPlan = true
        }
        completionHandler()
    }
}

@main
struct FitLogApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = Store.shared
    @StateObject private var rest = RestTimer()

    init() {
        Appearance.apply()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(rest)
                .preferredColorScheme(.dark)
                .environment(\.locale, Locale(identifier: "nl_NL"))
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var rest: RestTimer
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab = 0
    @State private var showOnboarding = false

    var body: some View {
        TabView(selection: $tab) {
            TodayScreen(tab: $tab)
                .tabItem { Label("Vandaag", systemImage: "house.fill") }
                .tag(0)
            TrainingScreen()
                .tabItem { Label("Training", systemImage: "dumbbell.fill") }
                .tag(1)
            FoodScreen()
                .tabItem { Label("Voeding", systemImage: "fork.knife") }
                .tag(2)
            ProgressScreen()
                .tabItem { Label("Voortgang", systemImage: "chart.line.uptrend.xyaxis") }
                .tag(3)
            ProfileScreen()
                .tabItem { Label("Profiel", systemImage: "person.fill") }
                .tag(4)
        }
        .fullScreenCover(isPresented: $store.showWorkout) {
            ActiveWorkoutView()
                .environmentObject(store)
                .environmentObject(rest)
        }
        .sheet(item: $store.finishedWorkout) { workout in
            NavigationStack {
                WorkoutDetailView(workout: workout, isSummary: true)
            }
            .environmentObject(store)
        }
        .sheet(isPresented: $store.showMealPlan) {
            NavigationStack {
                MealPlanView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Klaar") { store.showMealPlan = false }
                        }
                    }
            }
            .environmentObject(store)
        }
        .sheet(isPresented: $showOnboarding) {
            OnboardingView()
                .environmentObject(store)
                .interactiveDismissDisabled()
        }
        .tint(Theme.red)
        .onAppear {
            if !store.data.profile.onboarded { showOnboarding = true }
            Accent.current = store.data.profile.accent
            GymReminders.reschedule(store.data)
            MealReminders.reschedule(store.data)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                GymReminders.reschedule(store.data)
                MealReminders.reschedule(store.data)
                SmartPlanner.shared.checkStale()
            } else {
                store.save()
            }
        }
    }
}

/// Balk onderin als er een training bezig is maar het trainingsscherm verborgen is.
struct WorkoutBar: View {
    @EnvironmentObject var store: Store

    var body: some View {
        if let workout = store.data.activeWorkout, !store.showWorkout {
            Button {
                store.showWorkout = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "play.fill")
                    VStack(alignment: .leading, spacing: 2) {
                        Text(workout.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            Text("Bezig · " + Fmt.clock(context.date.timeIntervalSince(workout.startDate)))
                                .font(.caption)
                                .monospacedDigit()
                                .opacity(0.85)
                        }
                    }
                    Spacer()
                    Text("Ga verder").font(.subheadline.weight(.semibold))
                    Image(systemName: "chevron.up")
                }
                .foregroundStyle(Color.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Theme.red, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .padding(.horizontal, 12)
                .padding(.bottom, 8)
            }
            .buttonStyle(.plain)
        }
    }
}
