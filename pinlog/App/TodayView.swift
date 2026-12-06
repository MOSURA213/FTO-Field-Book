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
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(Date.now.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))
                Spacer()
                Menu {
                    ForEach(data.activeCompounds) { c in Button(c.name) { logging = c } }
                } label: {
                    Image(systemName: "plus").font(.system(size: 15, weight: .semibold))
                        .frame(width: 40, height: 40)
                        .background(Palette.accent, in: Circle())
                        .foregroundStyle(Palette.background)
                }
                .accessibilityLabel("Log a dose")
            }
            .font(Typeface.mono(11))
            .foregroundStyle(Palette.sub)
            Rectangle().fill(Palette.line).frame(height: 1).padding(.top, 8)
            greetingText
                .font(Typeface.serif(62))
                .lineSpacing(-6)
                .padding(.top, 18)
        }
        .padding(.top, 8)
    }

    private var greetingText: Text {
        let due = data.dueToday().count
        if data.activeCompounds.isEmpty { return Text("Apsis") }
        if due == 0 { return Text("All done ") + Text("today").font(Typeface.serif(62, .italic)).foregroundColor(Palette.accent) }
        let lead = due == 1 ? "One dose " : "\(Typeface.number(due)) doses "
        return Text(lead) + Text("today").font(Typeface.serif(62, .italic)).foregroundColor(Palette.accent)
    }

    private var greeting: String {
        let due = data.dueToday().count
        if data.activeCompounds.isEmpty { return "Apsis" }
        if due == 0 { return "All done" }
        return due == 1 ? "1 dose today" : "\(due) doses today"
    }

    private var statsRow: some View {
        let next = data.compoundsByDue.first(where: { !data.isDueToday($0) })
        return HStack(spacing: 0) {
            stat("on time", data.adherence().map { "\(Int(($0 * 100).rounded()))%" } ?? "—")
                .frame(maxWidth: .infinity, alignment: .leading)
            Rectangle().fill(Palette.line).frame(width: 1)
            stat("streak", "\(data.streakDays())d").padding(.leading, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
            Rectangle().fill(Palette.line).frame(width: 1)
            stat("next", next.flatMap { data.nextDue(for: $0) }.map { $0.formatted(.dateTime.weekday(.abbreviated)) } ?? "—", italic: true)
                .padding(.leading, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 10)
        .overlay(alignment: .top) { Rectangle().fill(Palette.line).frame(height: 1) }
        .overlay(alignment: .bottom) { Rectangle().fill(Palette.line).frame(height: 1) }
    }

    private func stat(_ label: String, _ value: String, italic: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            MonoLabel(label)
            Text(value).font(Typeface.serif(34, italic ? .italic : .semibold)).lineLimit(1).minimumScaleFactor(0.6)
        }
    }

    @ViewBuilder private var dueSection: some View {
        let due = data.dueToday()
        if !due.isEmpty {
            SectionTitle("Due today")
            ForEach(due) { c in
                DoseCard(compound: c, onLog: { logging = c }, onQuickLog: {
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
                    if c.id != upcoming.last?.id { Divider().overlay(Palette.stroke) }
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
                    if d.id != logged.last?.id { Divider().overlay(Palette.stroke) }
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
        Text(text.lowercased()).font(Typeface.mono(11)).foregroundStyle(Palette.sub).padding(.top, 6)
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

struct DoseCard: View {
    @EnvironmentObject var store: TrackerStore
    let compound: Compound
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
        let ink = Palette.background

        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(c.name).font(Typeface.serif(36, .semibold)).lineLimit(1).minimumScaleFactor(0.6)
                Spacer()
                Text(due.formatted(date: .omitted, time: .shortened)).font(Typeface.mono(12, bold: true))
            }
            Text(detailLine(c, dose: dose, units: units, site: site))
                .font(Typeface.mono(11))
                .foregroundStyle(Palette.cardHigh)
                .padding(.top, 6)
            if data.isOverdue(c) {
                Text("overdue").font(Typeface.mono(10, bold: true)).foregroundStyle(Palette.bad).padding(.top, 4)
            }
            if let units, c.syringe.showsUnits {
                HStack(spacing: 12) {
                    SyringeView(units: units, capacity: c.syringe.units, color: Palette.accent, track: Palette.track)
                        .frame(height: 14)
                    (Text(units.oneDecimal).font(Typeface.serif(26, .semibold))
                     + Text(" units").font(Typeface.serif(14, .italic)))
                }
                .padding(.top, 14)
                if let conc = data.concentration(for: c) {
                    Text("\(formatAmount(dose, c.unit)) ÷ \(conc.clean) \(c.unit.rawValue)/mL = \((dose / conc).threeDecimal) mL")
                        .font(Typeface.mono(10))
                        .foregroundStyle(Palette.cardHigh)
                        .padding(.top, 6)
                }
            }
            HStack(spacing: 8) {
                Button(action: onQuickLog) {
                    Text("Log dose").font(Typeface.mono(13, bold: true))
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(ink, in: Capsule())
                        .foregroundStyle(Palette.cream)
                }
                Button(action: onLog) {
                    Text("Edit").font(Typeface.mono(12))
                        .frame(minWidth: 70, minHeight: 50)
                        .overlay(Capsule().stroke(ink, lineWidth: 1.5))
                        .foregroundStyle(ink)
                }
                Menu {
                    Button("Skip this dose", systemImage: "forward.end", action: onSkip)
                } label: {
                    Image(systemName: "ellipsis").frame(width: 44, height: 50).foregroundStyle(ink)
                }
                .accessibilityLabel("More")
            }
            .buttonStyle(.plain)
            .padding(.top, 16)
        }
        .padding(20)
        .foregroundStyle(ink)
        .background(Palette.cream, in: SoftCard(radius: 30, tucked: 8))
    }

    private func detailLine(_ c: Compound, dose: Double, units: Double?, site: InjectionSite?) -> String {
        var parts = [formatAmount(dose, c.unit)]
        if let units { parts.append("\((units / 100).clean) mL") }
        if let site { parts.append(site.name.lowercased()) }
        if !c.titration.isEmpty { parts.append("week \(c.currentWeek())") }
        return parts.joined(separator: " — ")
    }
}

struct LoggedRow: View {
    @EnvironmentObject var store: TrackerStore
    let entry: DoseEntry

    var body: some View {
        let c = store.data.compound(entry.compoundID)
        HStack(spacing: 10) {
            Image(systemName: entry.isSkipped ? "forward.end.fill" : "checkmark.circle.fill")
                .foregroundStyle(entry.isSkipped ? Color.secondary : (c?.color ?? .gray))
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

    var body: some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        let days = (-3...3).map { cal.date(byAdding: .day, value: $0, to: today)! }
        HStack(spacing: 2) {
            ForEach(days, id: \.self) { day in
                let isSel = cal.isDate(day, inSameDayAs: selected)
                let mark = store.data.dayMark(day)
                Button { selected = day } label: {
                    VStack(spacing: 4) {
                        Text(day.formatted(.dateTime.weekday(.narrow))).font(Typeface.mono(9))
                        Text(day.formatted(.dateTime.day(.twoDigits))).font(Typeface.serif(22, .semibold))
                        Text(symbol(mark)).font(.system(size: 9)).foregroundStyle(color(mark, isSel))
                    }
                    .frame(maxWidth: .infinity, minHeight: 70)
                    .foregroundStyle(isSel ? Palette.background : Palette.cream)
                    .background {
                        if isSel { SoftCard(radius: 22, tucked: 6).fill(Palette.cream) }
                        else if cal.isDateInToday(day) { SoftCard(radius: 22, tucked: 6).stroke(Palette.line) }
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func symbol(_ m: TrackerData.DayMark) -> String {
        switch m {
        case .empty: return " "
        case .scheduled: return "·"
        case .taken: return "●"
        case .partial: return "◐"
        case .missed: return "○"
        }
    }

    private func color(_ m: TrackerData.DayMark, _ sel: Bool) -> Color {
        switch m {
        case .missed: return Palette.bad
        case .partial: return Palette.warn
        default: return sel ? Palette.background : Palette.cream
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
