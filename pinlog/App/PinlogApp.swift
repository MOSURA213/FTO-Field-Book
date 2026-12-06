import UIKit
import SwiftUI
import AppIntents
import UserNotifications
import LocalAuthentication

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        Reminders.registerCategories()
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        Reminders.handle(actionIdentifier: response.actionIdentifier, userInfo: response.notification.request.content.userInfo)
        NotificationCenter.default.post(name: .pinlogDataChanged, object: nil)
        completionHandler()
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
}

extension Notification.Name {
    static let pinlogDataChanged = Notification.Name("pinlogDataChanged")
}

@main
struct PinlogApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var store = TrackerStore()
    @Environment(\.scenePhase) private var scenePhase
    @State private var locked = true

    var body: some Scene {
        WindowGroup {
            ZStack {
                RootView()
                    .environmentObject(store)
                if store.data.settings.appLock && locked {
                    LockView { locked = false }
                }
            }
            .preferredColorScheme(.dark)
            .tint(Palette.accent)
            .fontDesign(.rounded)
            .onReceive(NotificationCenter.default.publisher(for: .pinlogDataChanged)) { _ in store.reload() }
            .task {
                if store.data.settings.remindersEnabled { _ = await Reminders.requestAuthorization() }
                Reminders.reschedule(store.data)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: store.reload()
            case .background: locked = true
            default: break
            }
        }
    }
}

final class TrackerStore: ObservableObject {
    @Published private(set) var data: TrackerData

    init() { data = TrackerFile.load() }

    func reload() { data = TrackerFile.load() }

    func update(_ change: (inout TrackerData) -> Void) {
        var copy = data
        change(&copy)
        data = copy
        TrackerFile.save(copy)
    }
}

struct PinlogShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: LogDoseIntent(),
                    phrases: ["Log a dose in \(.applicationName)", "Log my pin in \(.applicationName)"],
                    shortTitle: "Log dose", systemImageName: "syringe")
    }
}

struct RootView: View {
    var body: some View {
        TabView {
            TodayView().tabItem { Label("Today", systemImage: "sun.max.fill") }
            StackView().tabItem { Label("Stack", systemImage: "square.stack.3d.up.fill") }
            InsightsView().tabItem { Label("Insights", systemImage: "chart.xyaxis.line") }
            VialsView().tabItem { Label("Vials", systemImage: "testtube.2") }
            MoreView().tabItem { Label("More", systemImage: "ellipsis.circle.fill") }
        }
    }
}

struct LockView: View {
    let onUnlock: () -> Void
    @State private var failed = false

    var body: some View {
        ZStack {
            Palette.background.ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: "lock.fill").font(.system(size: 40)).foregroundStyle(Palette.accent)
                Text("Pinlog is locked").font(.title3.bold())
                Button("Unlock") { authenticate() }.buttonStyle(.borderedProminent)
                if failed { Text("Couldn't verify. Try again.").font(.caption).foregroundStyle(.secondary) }
            }
        }
        .onAppear { authenticate() }
    }

    private func authenticate() {
        let ctx = LAContext()
        var err: NSError?
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &err) else { onUnlock(); return }
        ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Unlock Pinlog") { ok, _ in
            DispatchQueue.main.async { if ok { onUnlock() } else { failed = true } }
        }
    }
}
