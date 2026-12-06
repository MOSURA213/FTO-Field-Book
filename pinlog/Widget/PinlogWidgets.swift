import WidgetKit
import SwiftUI
import AppIntents

@main
struct PinlogWidgets: WidgetBundle {
    var body: some Widget {
        CompoundWidget()
        OverviewWidget()
    }
}

// MARK: - Timeline

struct PinEntry: TimelineEntry {
    let date: Date
    let data: TrackerData
    let selectedID: UUID?

    /// The chosen compound, or whichever is due soonest.
    var focus: Compound? {
        if let selectedID, let c = data.compound(selectedID), c.isActive { return c }
        return data.compoundsByDue.first
    }
}

/// One entry now, plus one at each upcoming due time so "Due now" appears on time.
func buildTimeline(selectedID: UUID?) -> Timeline<PinEntry> {
    let data = TrackerFile.load()
    let now = Date.now
    let dueTimes = data.activeCompounds
        .compactMap { data.nextDue(for: $0) }
        .filter { $0 > now && $0 < now.addingTimeInterval(3 * 86400) }
        .sorted()
    var entries = [PinEntry(date: now, data: data, selectedID: selectedID)]
    for t in dueTimes.prefix(10) {
        entries.append(PinEntry(date: t, data: data, selectedID: selectedID))
    }
    return Timeline(entries: entries, policy: .after(now.addingTimeInterval(6 * 3600)))
}

struct SelectCompoundIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Choose compound"
    static var description = IntentDescription("Pick which compound this widget shows. Leave empty to show whatever is due next.")

    @Parameter(title: "Compound")
    var compound: CompoundEntity?

    init() {}
}

struct ConfigurableProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> PinEntry {
        PinEntry(date: .now, data: TrackerData(), selectedID: nil)
    }

    func snapshot(for configuration: SelectCompoundIntent, in context: Context) async -> PinEntry {
        PinEntry(date: .now, data: TrackerFile.load(), selectedID: configuration.compound.flatMap { UUID(uuidString: $0.id) })
    }

    func timeline(for configuration: SelectCompoundIntent, in context: Context) async -> Timeline<PinEntry> {
        buildTimeline(selectedID: configuration.compound.flatMap { UUID(uuidString: $0.id) })
    }
}

struct StaticProvider: TimelineProvider {
    func placeholder(in context: Context) -> PinEntry {
        PinEntry(date: .now, data: TrackerData(), selectedID: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (PinEntry) -> Void) {
        completion(PinEntry(date: .now, data: TrackerFile.load(), selectedID: nil))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PinEntry>) -> Void) {
        completion(buildTimeline(selectedID: nil))
    }
}

// MARK: - Widgets

struct CompoundWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PinlogCompound", intent: SelectCompoundIntent.self, provider: ConfigurableProvider()) { entry in
            CompoundWidgetView(entry: entry)
        }
        .configurationDisplayName("Next dose")
        .description("Countdown to your next dose, with a one-tap Log button.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct OverviewWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PinlogOverview", provider: StaticProvider()) { entry in
            OverviewWidgetView(entry: entry)
        }
        .configurationDisplayName("All compounds")
        .description("Everything you're running, soonest due first.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

// MARK: - Views

struct DueText: View {
    let due: Date?
    let now: Date
    var body: some View {
        if let due {
            if due <= now {
                Text("Due now").foregroundStyle(Palette.accent)
            } else {
                Text(due, style: .relative)
            }
        } else {
            Text("—")
        }
    }
}

struct CompoundWidgetView: View {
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
        let due = entry.data.nextDue(for: c)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Circle().fill(c.color).frame(width: 8, height: 8)
                Text(c.name).font(.caption.bold()).lineLimit(1)
            }
            Spacer(minLength: 0)
            Text(due.map { $0 <= entry.date ? "" : "Next in" } ?? "")
                .font(.caption2).foregroundStyle(.secondary)
            DueText(due: due, now: entry.date)
                .font(.title3.bold().monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Spacer(minLength: 0)
            Button(intent: LogDoseIntent(compoundID: c.id.uuidString, name: c.name)) {
                Label(formatAmount(c.defaultDose, c.unit), systemImage: "plus")
                    .font(.caption.bold())
                    .frame(maxWidth: .infinity)
            }
            .tint(c.color)
            .foregroundStyle(.black)
            .buttonStyle(.borderedProminent)
        }
        .foregroundStyle(.white)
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
        VStack(alignment: .leading) {
            Text(c.name).font(.headline).lineLimit(1)
            DueText(due: entry.data.nextDue(for: c), now: entry.date)
            if let last = entry.data.lastDose(for: c) {
                Text("Last \(last.date.formatted(.dateTime.weekday().hour()))").font(.caption)
            }
        }
    }

    private func inline(_ c: Compound) -> some View {
        if let due = entry.data.nextDue(for: c), due > entry.date {
            return Text("\(c.name) in \(due, style: .relative)")
        }
        return Text("\(c.name) due now")
    }
}

struct OverviewWidgetView: View {
    @Environment(\.widgetFamily) var family
    let entry: PinEntry

    var body: some View {
        let list = Array(entry.data.compoundsByDue.prefix(family == .systemLarge ? 7 : 3))
        VStack(alignment: .leading, spacing: 8) {
            if list.isEmpty {
                Text("Add a compound in Pinlog").font(.caption)
            }
            ForEach(list) { c in
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 2).fill(c.color).frame(width: 4)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(c.name).font(.subheadline.bold()).lineLimit(1)
                        DueText(due: entry.data.nextDue(for: c), now: entry.date)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(intent: LogDoseIntent(compoundID: c.id.uuidString, name: c.name)) {
                        Image(systemName: "plus")
                            .font(.caption.bold())
                    }
                    .tint(c.color)
                    .foregroundStyle(.black)
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.circle)
                }
                .frame(maxHeight: 40)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .containerBackground(for: .widget) { Palette.background }
    }
}
