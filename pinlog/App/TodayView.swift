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
            .sheet(item: $logging) { c in LogDoseSheet(compound: c) }
            .sheet(isPresented: $addingCompound) { PresetPicker() }
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Date.now.formatted(.dateTime.weekday(.wide).month().day()).uppercased())
                    .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Text(greeting).font(.largeTitle.bold())
            }
            Spacer()
            Menu {
                ForEach(data.activeCompounds) { c in
                    Button(c.name) { logging = c }
                }
            } label: {
                Image(systemName: "plus.circle.fill").font(.system(size: 30)).foregroundStyle(Palette.accent)
            }
        }
        .padding(.top, 8)
    }

    private var greeting: String {
        let due = data.dueToday().count
        if data.activeCompounds.isEmpty { return "Pinlog" }
        if due == 0 { return "All done" }
        return due == 1 ? "1 dose today" : "\(due) doses today"
    }

    private var statsRow: some View {
        HStack(spacing: 10) {
            StatTile(title: "Adherence", value: data.adherence().map { "\(Int(($0 * 100).rounded()))%" } ?? "—",
                     caption: "last 30 days", color: Palette.good)
            StatTile(title: "Streak", value: "\(data.streakDays())", caption: "days on track", color: Palette.accent)
            if let next = data.compoundsByDue.first(where: { !data.isDueToday($0) }), let due = data.nextDue(for: next) {
                StatTile(title: "Next", value: due.relativeDayLabel, caption: next.name, color: next.color)
            }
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
                    Text("Nothing due today").font(.headline)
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
                        Text(c.name).font(.subheadline.weight(.medium))
                        Spacer()
                        Text(formatAmount(c.dose(on: due), c.unit)).font(.subheadline).foregroundStyle(.secondary)
                        Text(due.relativeDayLabel).font(.subheadline.weight(.semibold)).frame(minWidth: 80, alignment: .trailing)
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
                    Text(c.name).font(.subheadline.weight(.medium))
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
            Text("Build your stack").font(.title3.bold())
            Text("Add what you run — pick from the library or make your own. Pinlog handles the schedule, syringe math, site rotation and levels.")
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
        Text(text.uppercased()).font(.caption.weight(.bold)).foregroundStyle(.secondary).padding(.top, 4)
    }
}

struct StatTile: View {
    let title: String
    let value: String
    let caption: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
            Text(value).font(.title3.bold().monospacedDigit()).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.6)
            Text(caption).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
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

        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                ZStack {
                    Circle().fill(c.color.opacity(0.18)).frame(width: 40, height: 40)
                    Image(systemName: c.kind.symbol).foregroundStyle(c.color)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(c.name).font(.headline)
                    HStack(spacing: 6) {
                        Text(formatAmount(dose, c.unit)).font(.subheadline.weight(.semibold))
                        if !c.titration.isEmpty { Pill(text: "Week \(c.currentWeek())", color: c.color) }
                        if data.isOverdue(c) { Pill(text: "Overdue", color: Palette.bad) }
                    }
                }
                Spacer()
                Text(due.formatted(date: .omitted, time: .shortened))
                    .font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            }

            if let units, c.syringe.showsUnits {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Draw").font(.caption).foregroundStyle(.secondary)
                        Text("\(units.clean) units").font(.caption.weight(.bold))
                        Text("· \((units / 100).clean) mL").font(.caption).foregroundStyle(.secondary)
                        Spacer()
                    }
                    SyringeView(units: units, capacity: c.syringe.units, color: c.color).frame(height: 26)
                }
            } else if let ml = data.concentration(for: c).map({ dose / $0 }), c.kind.isInjectable {
                Text("Draw \(ml.clean) mL").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }

            if let site {
                HStack(spacing: 6) {
                    Image(systemName: "mappin.and.ellipse").foregroundStyle(c.color)
                    Text("Next site: ").foregroundStyle(.secondary) + Text(site.name).bold()
                    Spacer()
                }
                .font(.caption)
            }

            HStack(spacing: 10) {
                Button(action: onQuickLog) {
                    Label("Log", systemImage: "checkmark").font(.subheadline.bold()).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent).tint(c.color).foregroundStyle(.black)
                Button(action: onLog) {
                    Label("Adjust", systemImage: "slider.horizontal.3").font(.subheadline).frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                Menu {
                    Button("Skip this dose", systemImage: "forward.end", action: onSkip)
                } label: {
                    Image(systemName: "ellipsis").frame(width: 36, height: 32)
                }
                .buttonStyle(.bordered)
            }
        }
        .card()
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
                Text(c?.name ?? "Removed compound").font(.subheadline.weight(.medium))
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
        HStack(spacing: 6) {
            ForEach(days, id: \.self) { day in
                let isSel = cal.isDate(day, inSameDayAs: selected)
                let mark = store.data.dayMark(day)
                Button { selected = day } label: {
                    VStack(spacing: 6) {
                        Text(day.formatted(.dateTime.weekday(.narrow))).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                        Text(day.formatted(.dateTime.day())).font(.subheadline.bold())
                        Circle().fill(color(mark)).frame(width: 6, height: 6)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(isSel ? Palette.cardHigh : Palette.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(cal.isDateInToday(day) ? Palette.accent.opacity(0.7) : Palette.stroke))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func color(_ m: TrackerData.DayMark) -> Color {
        switch m {
        case .empty: return .clear
        case .scheduled: return .white.opacity(0.35)
        case .taken: return Palette.good
        case .partial: return Palette.warn
        case .missed: return Palette.bad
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
