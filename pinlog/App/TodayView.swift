import SwiftUI

struct TodayView: View {
    @EnvironmentObject var store: TrackerStore
    @State private var logging: Compound?
    @State private var selectedDay = Calendar.current.startOfDay(for: .now)
    @State private var addingCompound = false

    private var data: TrackerData { store.data }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    WeekStrip(selected: $selectedDay)
                    if data.activeCompounds.isEmpty {
                        emptyState
                    } else {
                        statsRow
                        if Calendar.current.isDateInToday(selectedDay) {
                            dueSection
                            comingUp
                            loggedSection
                        } else {
                            DayDetail(day: selectedDay)
                        }
                        lowStock
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 30)
            }
            .background(Palette.background)
            .toolbar(.hidden, for: .navigationBar)
            .foregroundStyle(Palette.cream)
            .sheet(item: $logging) { c in LogDoseSheet(compound: c) }
            .sheet(isPresented: $addingCompound) { PresetPicker() }
        }
    }

    private var header: some View {
        let due = data.dueToday().count
        let done = data.loggedToday().count
        let total = due + done
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("APSIS").font(Typeface.label(13)).tracking(2.4)
                Text("アプシス").font(Typeface.jp(10, black: false)).foregroundStyle(Palette.sub)
                Spacer()
                Text(Date.now.formatted(.dateTime.month(.twoDigits).day(.twoDigits)).replacingOccurrences(of: "/", with: ".")
                     + " " + Date.now.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                    .font(Typeface.label(12, bold: false)).tracking(1)
                Menu {
                    ForEach(data.activeCompounds) { c in Button(c.name) { logging = c } }
                } label: {
                    Image(systemName: "plus").font(.system(size: 14, weight: .heavy))
                        .frame(width: 32, height: 32)
                        .background(Palette.accent, in: RoundedRectangle(cornerRadius: 3))
                        .foregroundStyle(Palette.background)
                }
                .accessibilityLabel("Log a dose")
            }
            if !data.activeCompounds.isEmpty {
                HStack(alignment: .top, spacing: 14) {
                    Text("\(total)")
                        .font(Typeface.display(168))
                        .foregroundStyle(Palette.accent)
                        .lineLimit(1).minimumScaleFactor(0.5)
                        .frame(height: 150)
                    VStack(alignment: .leading, spacing: -6) {
                        Text(total == 1 ? "DOSE" : "DOSES").font(Typeface.display(46))
                        Text(due == 0 && total > 0 ? "DONE." : "TODAY.").font(Typeface.display(46))
                        Text(progressLine(done: done, due: due))
                            .font(Typeface.label(10)).tracking(1.2).foregroundStyle(Palette.sub)
                            .padding(.top, 14)
                    }
                    .padding(.top, 26)
                    Spacer(minLength: 0)
                    VerticalJP(text: "本日の投与", size: 14)
                        .padding(.top, 6)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.top, 8)
    }

    private func progressLine(done: Int, due: Int) -> String {
        if done + due == 0 { return "REST DAY" }
        if due == 0 { return "ALL DONE" }
        if done == 0 { return "\(Typeface.number(due).uppercased()) TO GO" }
        return "\(Typeface.number(done).uppercased()) DONE   \(Typeface.number(due).uppercased()) TO GO"
    }

    private var statsRow: some View {
        let next = data.compoundsByDue.first(where: { !data.isDueToday($0) })
        return HStack(alignment: .top, spacing: 0) {
            stat("on time", data.adherence().map { "\(Int(($0 * 100).rounded()))%" } ?? "—", Palette.second)
            stat("streak", "\(data.streakDays())D", Palette.cream)
            stat("next", next.flatMap { data.nextDue(for: $0) }.map { $0.formatted(.dateTime.weekday(.abbreviated)).uppercased() } ?? "—", Palette.accent)
        }
    }

    private func stat(_ label: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            MonoLabel(label)
            Text(value).font(Typeface.display(32)).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var dueSection: some View {
        let due = data.dueToday()
        if !due.isEmpty {
            SectionTitle("Due today")
            ForEach(Array(due.enumerated()), id: \.element.id) { i, c in
                DoseCard(compound: c, index: i + 1, onLog: { logging = c }, onQuickLog: {
                    store.update { $0.log(compoundID: c.id) }
                }, onSkip: {
                    store.update { $0.skip(compoundID: c.id) }
                })
            }
        } else {
            HStack(spacing: 12) {
                Image(systemName: "checkmark.seal.fill").font(.title).foregroundStyle(Palette.good)
                VStack(alignment: .leading) {
                    Text("Nothing due today").font(Typeface.serif(24, .semibold))
                    Text("You're on schedule.").font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
            }
            .card()
        }
    }

    @ViewBuilder private var comingUp: some View {
        let upcoming = data.compoundsByDue.filter { !data.isDueToday($0) && data.nextDue(for: $0) != nil }.prefix(5)
        if !upcoming.isEmpty {
            SectionTitle("Coming up")
            VStack(spacing: 0) {
                ForEach(Array(upcoming)) { c in
                    let due = data.nextDue(for: c)!
                    HStack {
                        Circle().fill(c.color).frame(width: 8, height: 8)
                        Text(c.name).font(Typeface.serif(19, .semibold))
                        Spacer()
                        Text(formatAmount(c.dose(on: due), c.unit)).font(.subheadline).foregroundStyle(.secondary)
                        Text(due.relativeDayLabel).font(Typeface.serif(17, .italic)).frame(minWidth: 80, alignment: .trailing)
                    }
                    .padding(.vertical, 10)
                    if c.id != upcoming.last?.id { Hairline() }
                }
            }
            .card(padding: 14)
        }
    }

    @ViewBuilder private var loggedSection: some View {
        let logged = data.loggedToday()
        if !logged.isEmpty {
            SectionTitle("Logged today")
            VStack(spacing: 0) {
                ForEach(logged) { d in
                    LoggedRow(entry: d)
                    if d.id != logged.last?.id { Hairline() }
                }
            }
            .card(padding: 14)
        }
    }

    @ViewBuilder private var lowStock: some View {
        let low = data.activeCompounds.filter { c in
            if let left = data.dosesLeft(for: c) { return left <= data.settings.lowStockDoses }
            return false
        }
        if !low.isEmpty {
            SectionTitle("Running low")
            ForEach(low) { c in
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Palette.warn)
                    Text(c.name).font(Typeface.serif(19, .semibold))
                    Spacer()
                    Text("\(data.dosesLeft(for: c) ?? 0) doses left").font(.subheadline).foregroundStyle(.secondary)
                }
                .card(padding: 14)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "syringe.fill").font(.system(size: 44)).foregroundStyle(Palette.accent)
            Text("Build your stack").font(Typeface.serif(30))
            Text("Add what you run — pick from the library or make your own. Apsis handles the schedule, syringe math, site rotation and levels.")
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button { addingCompound = true } label: {
                Label("Add compound", systemImage: "plus").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent).controlSize(.large)
        }
        .card(padding: 24)
    }
}

struct SectionTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        if Typeface.isPrint {
            Text(text.uppercased()).font(Typeface.label(10)).tracking(1.8).foregroundStyle(Palette.sub).padding(.top, 14)
        } else {
            Text(text.lowercased()).font(Typeface.mono(11)).foregroundStyle(Palette.sub).padding(.top, 6)
        }
    }
}

struct StatTile: View {
    let title: String
    let value: String
    let caption: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            MonoLabel(title.lowercased())
            Text(value).font(Typeface.serif(28, .semibold)).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.6)
            Text(caption).font(Typeface.mono(9)).foregroundStyle(Palette.sub).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 12)
    }
}

/// Divider for the older themes; print themes separate with space only.
struct Hairline: View {
    var body: some View {
        if Typeface.isPrint { Color.clear.frame(height: 4) }
        else { Divider().overlay(Palette.stroke) }
    }
}

struct DoseCard: View {
    @EnvironmentObject var store: TrackerStore
    let compound: Compound
    var index: Int = 1
    let onLog: () -> Void
    let onQuickLog: () -> Void
    let onSkip: () -> Void

    var body: some View {
        let data = store.data
        let c = compound
        let due = data.nextDue(for: c) ?? .now
        let dose = c.dose(on: due)
        let units = data.syringeUnits(for: c, dose: dose)
        let site = c.kind.isInjectable && c.rotateSites ? data.suggestedSite(for: c) : nil
        let showUnits = units != nil && c.syringe.showsUnits

        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                CircledNumber(n: index)
                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 4 }
                Text(c.name.uppercased()).font(Typeface.display(34)).lineLimit(1).minimumScaleFactor(0.5)
                Spacer(minLength: 8)
                if let units, showUnits {
                    Text(units.oneDecimal).font(Typeface.display(42)).foregroundStyle(Palette.accent)
                } else {
                    Text(formatAmount(dose, c.unit).uppercased()).font(Typeface.display(30)).foregroundStyle(Palette.accent)
                }
            }
            HStack(alignment: .firstTextBaseline) {
                Text(detailLine(c, dose: dose, units: units, site: site))
                    .font(Typeface.label(9)).tracking(0.6).foregroundStyle(Palette.sub)
                    .lineLimit(2)
                Spacer()
                if showUnits {
                    Text("UNITS").font(Typeface.label(8)).tracking(1.4)
                }
            }
            .padding(.leading, 32)
            .padding(.top, 2)
            if data.isOverdue(c) {
                Text("OVERDUE").font(Typeface.label(9)).tracking(1.4)
                    .padding(.horizontal, 6).padding(.vertical, 3)
                    .background(Palette.accent, in: RoundedRectangle(cornerRadius: 2))
                    .foregroundStyle(Palette.background)
                    .padding(.leading, 32).padding(.top, 6)
            }
            if let units, showUnits {
                SyringeView(units: units, capacity: c.syringe.units, color: Palette.accent, track: Palette.tint)
                    .frame(height: 16)
                    .padding(.top, 14)
                if let conc = data.concentration(for: c) {
                    Text("\(formatAmount(dose, c.unit)) ÷ \(conc.clean) \(c.unit.rawValue)/ML = \((dose / conc).threeDecimal) ML".uppercased())
                        .font(Typeface.label(9, bold: false)).tracking(0.6)
                        .foregroundStyle(Palette.sub)
                        .padding(.top, 8)
                }
            }
            Button(action: onQuickLog) {
                HStack {
                    Spacer()
                    Text("LOG \(formatAmount(dose, c.unit))".uppercased()).font(Typeface.label(15)).tracking(2)
                    Spacer()
                }
                .overlay(alignment: .trailing) {
                    Text("記録").font(Typeface.jp(11)).padding(.trailing, 14)
                }
                .frame(minHeight: 52)
                .background(Palette.accent, in: RoundedRectangle(cornerRadius: 3))
                .foregroundStyle(Palette.background)
            }
            .buttonStyle(.plain)
            .padding(.top, 14)
            HStack(spacing: 22) {
                Button("EDIT", action: onLog)
                Button("SKIP", action: onSkip)
                Spacer()
            }
            .font(Typeface.label(10)).tracking(1.6)
            .foregroundStyle(Palette.sub)
            .buttonStyle(.plain)
            .padding(.top, 12)
        }
        .padding(.vertical, 6)
        .foregroundStyle(Palette.cream)
        .sensoryFeedback(.success, trigger: data.loggedToday().count)
    }

    private func detailLine(_ c: Compound, dose: Double, units: Double?, site: InjectionSite?) -> String {
        var parts = [formatAmount(dose, c.unit)]
        if let units { parts.append("\((units / 100).clean) ML") }
        if let site { parts.append(site.name) }
        if !c.titration.isEmpty { parts.append("WEEK \(c.currentWeek())") }
        return parts.joined(separator: "   ").uppercased()
    }
}

struct LoggedRow: View {
    @EnvironmentObject var store: TrackerStore
    let entry: DoseEntry

    var body: some View {
        let c = store.data.compound(entry.compoundID)
        HStack(spacing: 10) {
            if Typeface.isPrint {
                Text(entry.isSkipped ? "休" : "済").font(Typeface.jp(13))
                    .frame(width: 26, height: 26)
                    .background(entry.isSkipped ? Palette.tint : Palette.second, in: RoundedRectangle(cornerRadius: 2))
                    .foregroundStyle(entry.isSkipped ? Palette.sub : Palette.background)
            } else {
                Image(systemName: entry.isSkipped ? "forward.end.fill" : "checkmark.circle.fill")
                    .foregroundStyle(entry.isSkipped ? Color.secondary : (c?.color ?? .gray))
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(c?.name ?? "Removed compound").font(Typeface.serif(18, .semibold))
                HStack(spacing: 4) {
                    if let site = Sites.site(entry.siteID) { Text(site.name) }
                    if let note = entry.note, !entry.isSkipped { Text("· \(note)") }
                }
                .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 1) {
                Text(entry.isSkipped ? "Skipped" : formatAmount(entry.amount, c?.unit ?? .mg)).font(.subheadline.monospacedDigit())
                Text(entry.date.formatted(date: .omitted, time: .shortened)).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 8)
        .contextMenu {
            Button("Delete", systemImage: "trash", role: .destructive) {
                store.update { $0.deleteDose(entry.id) }
            }
        }
    }
}

struct WeekStrip: View {
    @EnvironmentObject var store: TrackerStore
    @Binding var selected: Date
    private static let kanji = ["日", "月", "火", "水", "木", "金", "土"]

    var body: some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        let days = (-3...3).map { cal.date(byAdding: .day, value: $0, to: today)! }
        HStack(spacing: 4) {
            ForEach(days, id: \.self) { day in
                let isSel = cal.isDate(day, inSameDayAs: selected)
                let mark = store.data.dayMark(day)
                let wd = cal.component(.weekday, from: day)
                Button { selected = day } label: {
                    VStack(spacing: 6) {
                        if Typeface.isPrint {
                            Text(Self.kanji[wd - 1]).font(Typeface.jp(13))
                                .foregroundStyle(isSel ? Palette.background : weekdayColor(wd))
                        } else {
                            Text(day.formatted(.dateTime.weekday(.narrow))).font(Typeface.mono(9))
                        }
                        Text(day.formatted(.dateTime.day())).font(Typeface.serif(24, .semibold))
                        markView(mark, isSel).frame(height: 8)
                    }
                    .frame(maxWidth: .infinity, minHeight: 84)
                    .foregroundStyle(isSel ? Palette.background : Palette.cream)
                    .background {
                        if isSel { SoftCard(radius: 22, tucked: 6).fill(Typeface.isPrint ? Palette.second : Palette.cream) }
                        else if cal.isDateInToday(day) && !Typeface.isPrint { SoftCard(radius: 22, tucked: 6).stroke(Palette.line) }
                    }
                }
                .buttonStyle(.plain)
                .sensoryFeedback(.selection, trigger: isSel)
            }
        }
    }

    private func weekdayColor(_ wd: Int) -> Color {
        wd == 1 ? Palette.accent : wd == 7 ? Palette.second : Palette.cream
    }

    @ViewBuilder private func markView(_ m: TrackerData.DayMark, _ sel: Bool) -> some View {
        let base = sel ? Palette.background : Palette.accent
        switch m {
        case .empty: Color.clear.frame(width: 8)
        case .scheduled: Rectangle().fill(sel ? Palette.background : Palette.sub).frame(width: 10, height: 2.5)
        case .taken: Circle().fill(base).frame(width: 8, height: 8)
        case .partial: HStack(spacing: 2) { Circle().fill(base).frame(width: 6); Circle().stroke(base, lineWidth: 1.5).frame(width: 6) }
        case .missed: Circle().stroke(sel ? Palette.background : Palette.bad, lineWidth: 1.5).frame(width: 8, height: 8)
        }
    }
}

struct DayDetail: View {
    @EnvironmentObject var store: TrackerStore
    let day: Date

    var body: some View {
        let data = store.data
        let cal = Calendar.current
        let logged = data.doses.filter { cal.isDate($0.date, inSameDayAs: day) }.sorted { $0.date < $1.date }
        let planned = data.activeCompounds.filter { data.scheduled($0, on: day) }
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(day.formatted(.dateTime.weekday(.wide).month().day()))
            if logged.isEmpty && planned.isEmpty {
                Text("Nothing scheduled.").foregroundStyle(.secondary).card()
            }
            if !logged.isEmpty {
                VStack(spacing: 0) { ForEach(logged) { LoggedRow(entry: $0) } }.card(padding: 14)
            }
            let pending = planned.filter { c in !logged.contains { $0.compoundID == c.id } }
            if !pending.isEmpty {
                VStack(spacing: 8) {
                    ForEach(pending) { c in
                        HStack {
                            Circle().fill(c.color).frame(width: 8, height: 8)
                            Text(c.name)
                            Spacer()
                            Text(formatAmount(c.dose(on: day), c.unit)).foregroundStyle(.secondary)
                            Text(day < cal.startOfDay(for: .now) ? "Missed" : "Planned")
                                .font(.caption.bold())
                                .foregroundStyle(day < cal.startOfDay(for: .now) ? Palette.bad : .secondary)
                        }
                        .font(.subheadline)
                    }
                }
                .card(padding: 14)
            }
        }
    }
}
