import WidgetKit
import SwiftUI
import AppIntents

@main
struct PinlogWidgets: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        NextDoseWidget()
    }
}

// MARK: - Timeline

struct PinEntry: TimelineEntry {
    let date: Date
    let data: TrackerData
    let selectedID: UUID?

    var focus: Compound? {
        if let selectedID, let c = data.compound(selectedID), c.isActive { return c }
        return data.compoundsByDue.first
    }
}

func buildTimeline(selectedID: UUID?) -> Timeline<PinEntry> {
    let data = TrackerFile.load()
    let now = Date.now
    let cal = Calendar.current
    var times = data.activeCompounds.compactMap { data.nextDue(for: $0) }
        .filter { $0 > now && $0 < now.addingTimeInterval(3 * 86400) }
    // Refresh at midnight so "today" rolls over.
    times.append(cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now))!)
    var entries = [PinEntry(date: now, data: data, selectedID: selectedID)]
    for t in Set(times).sorted().prefix(12) {
        entries.append(PinEntry(date: t, data: data, selectedID: selectedID))
    }
    return Timeline(entries: entries, policy: .after(now.addingTimeInterval(4 * 3600)))
}

struct SelectCompoundIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Choose compound"
    static var description = IntentDescription("Pick which compound this widget shows. Leave empty to show whatever is due next.")

    @Parameter(title: "Compound")
    var compound: CompoundEntity?

    init() {}
}

struct ConfigurableProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> PinEntry { PinEntry(date: .now, data: TrackerData(), selectedID: nil) }

    func snapshot(for configuration: SelectCompoundIntent, in context: Context) async -> PinEntry {
        PinEntry(date: .now, data: TrackerFile.load(), selectedID: configuration.compound.flatMap { UUID(uuidString: $0.id) })
    }

    func timeline(for configuration: SelectCompoundIntent, in context: Context) async -> Timeline<PinEntry> {
        buildTimeline(selectedID: configuration.compound.flatMap { UUID(uuidString: $0.id) })
    }
}

struct StaticProvider: TimelineProvider {
    func placeholder(in context: Context) -> PinEntry { PinEntry(date: .now, data: TrackerData(), selectedID: nil) }

    func getSnapshot(in context: Context, completion: @escaping (PinEntry) -> Void) {
        completion(PinEntry(date: .now, data: TrackerFile.load(), selectedID: nil))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PinEntry>) -> Void) {
        completion(buildTimeline(selectedID: nil))
    }
}

// MARK: - Widgets

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PinlogOverview", provider: StaticProvider()) { entry in
            TodayWidgetView(entry: entry)
        }
        .configurationDisplayName("Today's doses")
        .description("What's due today with units to draw, and a log button for each.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct NextDoseWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PinlogCompound", intent: SelectCompoundIntent.self, provider: ConfigurableProvider()) { entry in
            NextDoseView(entry: entry)
        }
        .configurationDisplayName("Next dose")
        .description("Countdown, dose, syringe units and next site.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

// MARK: - Views

struct DueLabel: View {
    let due: Date?
    let now: Date
    var body: some View {
        if let due {
            if due <= now { Text("Due now").foregroundStyle(Palette.accent) }
            else if Calendar.current.isDate(due, inSameDayAs: now) { Text(due, style: .time) }
            else if due.timeIntervalSince(now) < 86400 * 2 { Text(due, style: .relative) }
            else { Text(due.formatted(.dateTime.weekday(.abbreviated))) }
        } else {
            Text("—")
        }
    }
}

struct TodayWidgetView: View {
    @Environment(\.widgetFamily) var family
    let entry: PinEntry

    var body: some View {
        let data = entry.data
        let due = data.dueToday(now: entry.date)
        let logged = data.loggedToday(now: entry.date)
        let limit = family == .systemLarge ? 6 : 3
        let later = data.compoundsByDue.filter { !data.isDueToday($0, now: entry.date) && data.nextDue(for: $0) != nil }

        VStack(alignment: .leading, spacing: 8) {
            HStack {
                (Text(due.isEmpty ? "All done " : "\(Typeface.number(due.count)) ") + Text("today").font(Typeface.serif(22, .italic)).foregroundColor(Palette.accent)).font(Typeface.serif(22))
                Spacer()
                if !logged.isEmpty {
                    Label("\(logged.count)", systemImage: "checkmark.circle.fill").font(.caption.bold()).foregroundStyle(Palette.good)
                }
            }
            if due.isEmpty {
                ForEach(Array(later.prefix(limit))) { c in
                    HStack {
                        Circle().fill(c.color).frame(width: 7, height: 7)
                        Text(c.name).font(Typeface.serif(14, .semibold)).lineLimit(1)
                        Spacer()
                        DueLabel(due: data.nextDue(for: c), now: entry.date).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
            }
            ForEach(Array(due.prefix(limit))) { c in
                let dose = c.dose(on: entry.date)
                let units = data.syringeUnits(for: c, dose: dose)
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 2).fill(c.color).frame(width: 4)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(c.name).font(Typeface.serif(16, .semibold)).lineLimit(1)
                        HStack(spacing: 4) {
                            Text(formatAmount(dose, c.unit))
                            if let units, c.syringe.showsUnits { Text("· \(Int(units.rounded())) u") }
                            if family == .systemLarge, c.rotateSites, c.kind.isInjectable, let s = data.suggestedSite(for: c) {
                                Text("· \(s.short)")
                            }
                        }
                        .font(Typeface.mono(10)).foregroundStyle(Palette.sub).lineLimit(1)
                    }
                    Spacer()
                    Button(intent: LogDoseIntent(compoundID: c.id.uuidString, name: c.name)) {
                        Image(systemName: "checkmark").font(.caption.bold())
                    }
                    .tint(Palette.accent).foregroundStyle(Palette.background)
                    .buttonStyle(.borderedProminent).buttonBorderShape(.circle)
                }
                .frame(maxHeight: 40)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Palette.cream)
        .containerBackground(for: .widget) { Palette.background }
    }
}

struct NextDoseView: View {
    @Environment(\.widgetFamily) var family
    let entry: PinEntry

    var body: some View {
        Group {
            if let c = entry.focus {
                switch family {
                case .accessoryCircular: circular(c)
                case .accessoryRectangular: rectangular(c)
                case .accessoryInline: inline(c)
                default: small(c)
                }
            } else {
                Text("Add a compound in Pinlog").font(.caption)
            }
        }
        .containerBackground(for: .widget) { Palette.background }
    }

    private func small(_ c: Compound) -> some View {
        let data = entry.data
        let due = data.nextDue(for: c)
        let dose = c.dose(on: due ?? entry.date)
        let units = data.syringeUnits(for: c, dose: dose)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                Circle().fill(c.color).frame(width: 8, height: 8)
                Text(c.name).font(Typeface.mono(10)).lineLimit(1)
            }
            DueLabel(due: due, now: entry.date)
                .font(Typeface.serif(30)).lineLimit(1).minimumScaleFactor(0.5)
            HStack(spacing: 4) {
                Text(formatAmount(dose, c.unit))
                if let units, c.syringe.showsUnits { Text("· \(Int(units.rounded()))u") }
            }
            .font(Typeface.mono(9)).foregroundStyle(Palette.sub)
            if let units, c.syringe.showsUnits {
                SyringeView(units: units, capacity: c.syringe.units, color: c.color, showTicks: false).frame(height: 12)
            }
            Spacer(minLength: 0)
            Button(intent: LogDoseIntent(compoundID: c.id.uuidString, name: c.name)) {
                Label("Log", systemImage: "checkmark").font(Typeface.mono(11, bold: true)).frame(maxWidth: .infinity)
            }
            .tint(Palette.accent).foregroundStyle(Palette.background).buttonStyle(.borderedProminent)
        }
        .foregroundStyle(Palette.cream)
    }

    private func circular(_ c: Compound) -> some View {
        Gauge(value: entry.data.intervalProgress(for: c, at: entry.date)) {
            Image(systemName: "syringe")
        } currentValueLabel: {
            Text(String(c.name.prefix(2)))
        }
        .gaugeStyle(.accessoryCircularCapacity)
    }

    private func rectangular(_ c: Compound) -> some View {
        let data = entry.data
        let due = data.nextDue(for: c)
        let dose = c.dose(on: due ?? entry.date)
        let units = data.syringeUnits(for: c, dose: dose)
        return VStack(alignment: .leading, spacing: 1) {
            Text(c.name).font(Typeface.serif(17, .semibold)).lineLimit(1)
            DueLabel(due: due, now: entry.date)
            Text("\(formatAmount(dose, c.unit))\(units.map { " · \(Int($0.rounded()))u" } ?? "")").font(.caption)
        }
    }

    private func inline(_ c: Compound) -> some View {
        if let due = entry.data.nextDue(for: c), due > entry.date {
            return Text("\(c.name) \(due, style: .relative)")
        }
        return Text("\(c.name) due now")
    }
}
