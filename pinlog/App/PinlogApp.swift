import SwiftUI
import AppIntents

@main
struct PinlogApp: App {
    @StateObject private var store = TrackerStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
                .tint(Palette.accent)
        }
        .onChange(of: scenePhase) { _, phase in
            // The widget button may have logged a dose while the app was closed.
            if phase == .active { store.reload() }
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
        AppShortcut(
            intent: LogDoseIntent(),
            phrases: ["Log a dose in \(.applicationName)", "Log my pin in \(.applicationName)"],
            shortTitle: "Log dose",
            systemImageName: "syringe"
        )
    }
}

struct RootView: View {
    var body: some View {
        TabView {
            DashboardView()
                .tabItem { Label("Today", systemImage: "clock") }
            LevelsView()
                .tabItem { Label("Levels", systemImage: "chart.xyaxis.line") }
            HistoryView()
                .tabItem { Label("History", systemImage: "list.bullet") }
        }
    }
}
