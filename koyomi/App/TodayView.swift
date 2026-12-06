import SwiftUI

struct TodayView: View {
    @EnvironmentObject var store: PlannerStore
    @State private var adding: EntryKind?
    @State private var editing: Entry?
    @State private var showSeason = false
    @State private var showEvening = false
    @State private var editingFocus = false
    @State private var focusDraft = ""

    private let today = Date.now.startOfDay

    var body: some View {
        let ko = Seasons.current(today)
        let week = Calendar(identifier: .iso8601).component(.weekOfYear, from: today)
        let wd = Calendar.current.component(.weekday, from: today)
        let log = store.log(today)
        let kaizen = store.log(today.adding(days: -1)).kaizen

        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Masthead(right: "WEEK \(week)")

                // Date and season
                HStack(alignment: .top, spacing: 12) {
                    Text(today.formatted(.dateTime.day()))
                        .font(Face.head(200))
                        .foregroundStyle(Ink.vermilion)
                        .printed()
                        .lineLimit(1).minimumScaleFactor(0.5)
                        .frame(height: 170)
                    VerticalKanji(text: Seasons.weekdayKanji[wd - 1] + "曜日", size: 15)
                        .padding(.top, 8)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(today.formatted(.dateTime.weekday(.wide)).uppercased())
                            .font(Face.head(42)).foregroundStyle(Ink.sumi)
                            .lineLimit(1).minimumScaleFactor(0.6)
                        Caps(today.formatted(.dateTime.month(.wide).year()))
                        Button { showSeason = true } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    Text(ko.kanji).font(Face.jp(15)).foregroundStyle(Ink.indigo)
                                    Text("KŌ \(ko.id) OF 72").font(Face.label(9)).tracking(1.2).foregroundStyle(Ink.mute)
                                }
                                Text(ko.english).font(Face.text(16)).foregroundStyle(Ink.sumi)
                                    .multilineTextAlignment(.leading)
                                Text(seasonLine(ko)).font(Face.text(13)).foregroundStyle(Ink.mute)
                            }
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 10)
                    }
                    .padding(.top, 18)
                }

                // Kaizen from last night
                if !kaizen.isEmpty {
                    InkBlock(color: Ink.indigo) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                Text("改善").font(Face.jp(11))
                                Text("1% BETTER TODAY").font(Face.label(10)).tracking(1.6)
                            }
                            Text(kaizen).font(Face.text(18))
                        }
                        .foregroundStyle(Ink.paper)
                    }
                }

                // Focus
                Button {
                    focusDraft = log.focus
                    editingFocus = true
                } label: {
                    InkBlock(color: Ink.sumi) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("FOCUS").font(Face.label(10)).tracking(1.8)
                            Text(log.focus.isEmpty ? "Tap to set the one thing for today" : log.focus)
                                .font(Face.text(log.focus.isEmpty ? 16 : 20))
                                .opacity(log.focus.isEmpty ? 0.7 : 1)
                        }
                        .foregroundStyle(Ink.paper)
                    }
                }
                .buttonStyle(.plain)

                schedule
                todo
                eveningButton
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .sheet(item: $adding) { kind in EntryEditor(entry: Entry(day: today, kind: kind)) }
        .sheet(item: $editing) { e in EntryEditor(entry: e, isNew: false) }
        .sheet(isPresented: $showSeason) { SeasonView() }
        .sheet(isPresented: $showEvening) { EveningView(day: today) }
        .alert("Today's focus", isPresented: $editingFocus) {
            TextField("The one thing", text: $focusDraft)
            Button("Save") { store.setLog(today) { $0.focus = focusDraft } }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func seasonLine(_ ko: Ko) -> String {
        let left = Seasons.daysLeft(today)
        let next = Seasons.next(after: ko)
        if left <= 1 {
            return next.sekki.kanji != ko.sekki.kanji ? "\(next.sekki.english) begins tomorrow" : "Next season tomorrow"
        }
        return "\(left) days left in this season"
    }

    // MARK: Schedule

    private var schedule: some View {
        let items = store.schedule(on: today)
        let full = store.fullness(on: today)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                Caps("Schedule")
                Text("予定").font(Face.jp(11)).foregroundStyle(Ink.mute)
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Ink.tint)
                            Capsule().fill(full > 0.8 ? Ink.vermilion : Ink.sumi).frame(width: g.size.width * full)
                        }
                    }
                    .frame(width: 120, height: 7)
                    .printed()
                    Text(full > 0.8 ? "OVER 80%. LEAVE SOME ROOM" : "\(Int(full * 100))% FULL")
                        .font(Face.label(8)).tracking(1.2)
                        .foregroundStyle(full > 0.8 ? Ink.vermilion : Ink.mute)
                }
            }
            if items.isEmpty {
                Text("Nothing booked. A whole day of ma.").font(Face.text(16)).foregroundStyle(Ink.mute)
            }
            ForEach(items) { e in
                Button { editing = e } label: { ScheduleRow(entry: e) }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("Move to tomorrow", systemImage: "arrow.right") { store.moveToTomorrow(e) }
                        Button("Delete", systemImage: "trash", role: .destructive) { store.delete(e) }
                    }
            }
            HStack(spacing: 18) {
                AddButton(title: "+ EVENT") { adding = .event }
                AddButton(title: "+ 間 MA") { adding = .ma }
            }
        }
    }

    // MARK: To do

    private var todo: some View {
        let items = store.tasks(on: today)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Caps("To do")
                Spacer()
                Text("やること").font(Face.jp(11)).foregroundStyle(Ink.mute)
            }
            ForEach(items) { e in
                HStack(spacing: 14) {
                    CheckBox(done: e.done) { store.toggle(e) }
                    Text(e.title).font(Face.text(19))
                        .foregroundStyle(e.done ? Ink.mute : Ink.sumi)
                        .strikethrough(e.done, color: Ink.mute)
                    Spacer()
                }
                .contentShape(Rectangle())
                .onTapGesture { editing = e }
                .contextMenu {
                    Button("Move to tomorrow", systemImage: "arrow.right") { store.moveToTomorrow(e) }
                    Button("Let it go", systemImage: "leaf") { store.letGo(e) }
                    Button("Delete", systemImage: "trash", role: .destructive) { store.delete(e) }
                }
            }
            AddButton(title: "+ TO DO") { adding = .task }
        }
    }

    private var eveningButton: some View {
        Button { showEvening = true } label: {
            HStack {
                Spacer()
                Text("CLOSE THE DAY").font(Face.label(15)).tracking(2.6)
                Text("夜").font(Face.jp(14))
                Spacer()
            }
            .foregroundStyle(Ink.paper)
            .frame(minHeight: 54)
            .background { Capsule().fill(Ink.indigo).printed() }
        }
        .buttonStyle(.plain)
        .padding(.top, 6)
    }
}

extension EntryKind: Identifiable { var id: String { rawValue } }

struct ScheduleRow: View {
    let entry: Entry
    var body: some View {
        if entry.kind == .ma {
            HStack(alignment: .top, spacing: 14) {
                Text("間").font(Face.jp(24)).foregroundStyle(Ink.mute)
                VStack(alignment: .leading, spacing: 2) {
                    Text("MA").font(Face.label(11)).tracking(2).foregroundStyle(Ink.mute)
                    Text("\(timeRange) \(entry.note.isEmpty ? "left open on purpose" : entry.note)")
                        .font(Face.text(15)).foregroundStyle(Ink.mute)
                }
                Spacer()
            }
            .padding(14)
            .background { RoundedRectangle(cornerRadius: 5).fill(Ink.tint).printed() }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                RoundedRectangle(cornerRadius: 2).fill(Ink.named(entry.ink)).frame(width: 6, height: 26)
                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 4 }
                    .printed()
                Text(entry.time.map { $0.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute()) } ?? "--:--")
                    .font(Face.head(26)).foregroundStyle(Ink.sumi)
                    .frame(width: 66, alignment: .leading)
                VStack(alignment: .leading, spacing: 1) {
                    Text(entry.title).font(Face.text(20)).foregroundStyle(Ink.sumi)
                    if !entry.note.isEmpty { Text(entry.note).font(Face.text(15)).foregroundStyle(Ink.mute) }
                }
                Spacer()
            }
        }
    }

    private var timeRange: String {
        guard let t = entry.time else { return "" }
        let end = t.addingTimeInterval(Double(entry.minutes) * 60)
        let f = Date.FormatStyle.dateTime.hour(.twoDigits(amPM: .omitted)).minute()
        return "\(t.formatted(f)) to \(end.formatted(f)),"
    }
}

struct CheckBox: View {
    let done: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            ZStack {
                if done {
                    RoundedRectangle(cornerRadius: 3).fill(Ink.indigo).printed()
                    Image(systemName: "checkmark").font(.system(size: 13, weight: .heavy)).foregroundStyle(Ink.paper)
                } else {
                    RoundedRectangle(cornerRadius: 3).stroke(Ink.sumi, lineWidth: 2).printed()
                }
            }
            .frame(width: 24, height: 24)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.success, trigger: done)
    }
}

struct AddButton: View {
    let title: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(Face.label(11)).tracking(1.8).foregroundStyle(Ink.vermilion)
        }
        .buttonStyle(.plain)
    }
}
