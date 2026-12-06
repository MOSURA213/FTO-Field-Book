import SwiftUI
import WidgetKit

@main
struct KoyomiApp: App {
    @StateObject private var store = PlannerStore()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(.light)
                .tint(Ink.vermilion)
        }
        .onChange(of: phase) { _, p in if p == .background { WidgetCenter.shared.reloadAllTimelines() } }
    }
}

enum Page: String, CaseIterable { case today, week, habits, notes }

struct RootView: View {
    @State private var tab: Page = .today

    var body: some View {
        ZStack(alignment: .bottom) {
            Paper()
            Group {
                switch tab {
                case .today: TodayView()
                case .week: WeekView()
                case .habits: HabitsView()
                case .notes: NotesView()
                }
            }
            .safeAreaPadding(.bottom, 74)
            TabBar(tab: $tab)
        }
    }
}

/// Our own bottom bar, so the type can be big and printed.
struct TabBar: View {
    @Binding var tab: Page
    var body: some View {
        HStack(spacing: 0) {
            ForEach(Page.allCases, id: \.self) { t in
                Button {
                    tab = t
                } label: {
                    Text(t.rawValue.uppercased())
                        .font(Face.head(22))
                        .tracking(0.8)
                        .foregroundStyle(tab == t ? Ink.vermilion : Ink.sumi)
                        .frame(maxWidth: .infinity, minHeight: 58)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .background { RoundedRectangle(cornerRadius: 16).fill(Ink.tint).printed() }
        .padding(.horizontal, 14)
        .padding(.bottom, 4)
        .sensoryFeedback(.selection, trigger: tab)
    }
}

/// Wordmark row used at the top of every screen.
struct Masthead: View {
    var right: String
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("NAGORI").font(Face.wide(15)).tracking(3).foregroundStyle(Ink.sumi)
            Text("名残").font(Face.jp(13)).foregroundStyle(Ink.vermilion)
            Spacer()
            Caps(right)
        }
        .padding(.top, 8)
    }
}
