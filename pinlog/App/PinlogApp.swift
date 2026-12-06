import UIKit
import SwiftUI
import AppIntents
import WidgetKit
import UserNotifications
import LocalAuthentication

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        Reminders.registerCategories()
        ThemeStore.migrateToPrint()
        Self.styleChrome()
        return true
    }

    static func styleChrome() {
        let theme = ThemeStore.current
        let t = theme.colors
        let bigName = theme.isPrint ? "ApsisDisplay-Heavy" : "PinlogSerif-Medium"
        let smallName = theme.isPrint ? "ApsisLabel-Bold" : "PinlogSerif-SemiBold"
        let tabName = theme.isPrint ? "ApsisDisplay-Heavy" : "PinlogMono-Regular"
        let cream = UIColor(hex: t.ink)
        let sub = UIColor(hex: t.sub)
        let accent = UIColor(hex: t.accent)
        let bg = UIColor(hex: t.bg)

        let nav = UINavigationBarAppearance()
        nav.configureWithTransparentBackground()
        nav.backgroundColor = bg
        if let big = UIFont(name: bigName, size: theme.isPrint ? 44 : 40) {
            nav.largeTitleTextAttributes = [.font: big, .foregroundColor: cream]
        }
        if let small = UIFont(name: smallName, size: theme.isPrint ? 14 : 18) {
            nav.titleTextAttributes = [.font: small, .foregroundColor: cream]
        }
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav

        let tab = UITabBarAppearance()
        tab.configureWithOpaqueBackground()
        tab.backgroundColor = bg
        tab.shadowColor = theme.isPrint ? .clear : UIColor(hex: t.line)
        if let mono = UIFont(name: tabName, size: theme.isPrint ? 15 : 10) {
            for item in [tab.stackedLayoutAppearance, tab.inlineLayoutAppearance, tab.compactInlineLayoutAppearance] {
                item.normal.titleTextAttributes = [.font: mono, .foregroundColor: sub]
                item.selected.titleTextAttributes = [.font: mono, .foregroundColor: accent]
                item.normal.iconColor = sub
                item.selected.iconColor = accent
                if theme.isPrint {
                    item.normal.titlePositionAdjustment = UIOffset(horizontal: 0, vertical: -14)
                    item.selected.titlePositionAdjustment = UIOffset(horizontal: 0, vertical: -14)
                }
            }
        }
        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab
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
    @AppStorage(ThemeStore.key, store: ThemeStore.defaults) private var themeRaw = AppTheme.sumi.rawValue

    var body: some Scene {
        WindowGroup {
            ZStack {
                RootView()
                    .environmentObject(store)
                    .id(themeRaw)
                if store.data.settings.appLock && locked {
                    LockView { locked = false }
                }
            }
            .preferredColorScheme((AppTheme(rawValue: themeRaw) ?? .sumi).isLight ? .light : .dark)
            .tint(Palette.accent)
            .background(Palette.background.ignoresSafeArea())
            .onChange(of: themeRaw) { _, _ in
                AppDelegate.styleChrome()
                WidgetCenter.shared.reloadAllTimelines()
            }
            .foregroundStyle(Palette.cream)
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
            TodayView().tabItem { tab("Today", "sun.max.fill") }
            StackView().tabItem { tab("Stack", "square.stack.3d.up.fill") }
            InsightsView().tabItem { tab("Levels", "chart.xyaxis.line") }
            VialsView().tabItem { tab("Vials", "testtube.2") }
            MoreView().tabItem { tab("More", "ellipsis.circle.fill") }
        }
    }

    /// Print themes use type-only tabs; the older themes keep icons.
    @ViewBuilder private func tab(_ title: String, _ icon: String) -> some View {
        if Typeface.isPrint {
            Text(title.uppercased())
        } else {
            Label(title, systemImage: icon)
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
                Text("Apsis is locked").font(Typeface.serif(30))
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
        ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Unlock Apsis") { ok, _ in
            DispatchQueue.main.async { if ok { onUnlock() } else { failed = true } }
        }
    }
}
