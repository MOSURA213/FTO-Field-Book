import SwiftUI

struct WeekView: View {
    @EnvironmentObject var store: PlannerStore
    @State private var adding: Entry?

    var body: some View {
        let start = Date.now.startOfDay
        let days = (0..<7).map { start.adding(days: $0) }
        let all = days.flatMap { store.entries(on: $0) }.filter { !$0.letGo }
        let f = Date.FormatStyle.dateTime.month(.abbreviated).day()

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Masthead(right: "\(days[0].formatted(f)) TO \(days[6].formatted(f))".uppercased())
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: -8) {
                        Text("THIS").font(Face.head(64)).foregroundStyle(Ink.sumi)
                        Text("WEEK.").font(Face.head(64)).foregroundStyle(Ink.vermilion).printed()
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Caps("\(all.filter { $0.kind == .task }.count) things")
                        Caps("\(all.filter { $0.kind == .event }.count) events")
                        Caps("\(all.filter { $0.kind == .ma }.count) blocks of ma")
                    }
                    .padding(.top, 18).padding(.leading, 12)
                    Spacer()
                    VerticalKanji(text: "今週", size: 16, color: Ink.indigo)
                }
                VStack(spacing: 6) {
                    ForEach(days, id: \.self) { day in
                        DayRow(day: day, items: store.entries(on: day).filter { !$0.letGo })
                            .onTapGesture { adding = Entry(day: day, kind: .event) }
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .sheet(item: $adding) { e in EntryEditor(entry: e) }
    }
}

struct DayRow: View {
    let day: Date
    let items: [Entry]

    var body: some View {
        let wd = Calendar.current.component(.weekday, from: day)
        let color = wd == 1 ? Ink.vermilion : wd == 7 ? Ink.indigo : Ink.sumi
        let isToday = Calendar.current.isDateInToday(day)
        HStack(alignment: .center, spacing: 14) {
            VStack(spacing: 2) {
                Text(Seasons.weekdayKanji[wd - 1]).font(Face.jp(19))
                Text(day.formatted(.dateTime.weekday(.abbreviated)).uppercased()).font(Face.label(8)).tracking(1.2)
            }
            .foregroundStyle(color)
            .frame(width: 40)
            Text(day.formatted(.dateTime.day())).font(Face.head(42)).foregroundStyle(color)
                .frame(width: 50)
            ChipFlow(items: items)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 8)
        .background {
            if isToday { RoundedRectangle(cornerRadius: 6).fill(Ink.tint).printed() }
        }
        .contentShape(Rectangle())
    }
}

/// Events and to-dos as small ink tags.
struct ChipFlow: View {
    let items: [Entry]
    var body: some View {
        if items.isEmpty {
            Text("free").font(Face.text(16)).foregroundStyle(Ink.mute)
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) { ForEach(items.prefix(3)) { chip($0) } }
                HStack(spacing: 6) { ForEach(items.prefix(2)) { chip($0) }; more(items.count - 2) }
                HStack(spacing: 6) { ForEach(items.prefix(1)) { chip($0) }; more(items.count - 1) }
            }
        }
    }

    private func chip(_ e: Entry) -> some View {
        let color: Color = e.kind == .ma ? Ink.tint : e.kind == .task ? Ink.sumi : Ink.named(e.ink == "sumi" ? "indigo" : e.ink)
        let label = e.kind == .ma ? "間" : e.time.map { "\(e.title) \($0.formatted(.dateTime.hour().minute()))" } ?? e.title
        return Text(label).font(Face.text(15)).lineLimit(1)
            .foregroundStyle(e.kind == .ma ? Ink.mute : Ink.paper)
            .padding(.horizontal, 11).padding(.vertical, 5)
            .background { Capsule().fill(color).printed() }
    }

    @ViewBuilder private func more(_ n: Int) -> some View {
        if n > 0 { Text("+\(n)").font(Face.head(18)).foregroundStyle(Ink.mute) }
    }
}
