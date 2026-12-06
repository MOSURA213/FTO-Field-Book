import WidgetKit
import SwiftUI

@main
struct KoyomiWidgets: WidgetBundle {
    var body: some Widget { SeasonWidget() }
}

struct SeasonEntry: TimelineEntry { let date: Date }

struct SeasonProvider: TimelineProvider {
    func placeholder(in context: Context) -> SeasonEntry { SeasonEntry(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (SeasonEntry) -> Void) { completion(SeasonEntry(date: .now)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<SeasonEntry>) -> Void) {
        let now = Date.now
        let midnight = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: now)) ?? now.addingTimeInterval(86400)
        completion(Timeline(entries: [SeasonEntry(date: now), SeasonEntry(date: midnight)], policy: .after(midnight)))
    }
}

struct SeasonWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "KoyomiSeason", provider: SeasonProvider()) { entry in
            SeasonWidgetView(entry: entry)
        }
        .configurationDisplayName("Microseason")
        .description("Today's date and which of the 72 seasons you're in.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

struct SeasonWidgetView: View {
    @Environment(\.widgetFamily) var family
    let entry: SeasonEntry

    var body: some View {
        let ko = Seasons.current(entry.date)
        let wd = Calendar.current.component(.weekday, from: entry.date)
        Group {
            switch family {
            case .accessoryInline:
                Text("\(ko.kanji) \(ko.english)")
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 1) {
                    Text(ko.kanji).font(Face.jp(15))
                    Text(ko.english).font(Face.text(14)).lineLimit(2)
                }
            case .systemMedium:
                HStack(alignment: .top, spacing: 12) {
                    Text(entry.date.formatted(.dateTime.day()))
                        .font(Face.head(96)).foregroundStyle(Ink.vermilion).printed()
                        .lineLimit(1).minimumScaleFactor(0.5)
                    VerticalKanji(text: Seasons.weekdayKanji[wd - 1] + "曜日", size: 12)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(entry.date.formatted(.dateTime.weekday(.wide)).uppercased()).font(Face.head(26)).foregroundStyle(Ink.sumi)
                        Text(ko.kanji).font(Face.jp(14)).foregroundStyle(Ink.indigo)
                        Text(ko.english).font(Face.text(14)).foregroundStyle(Ink.sumi).lineLimit(2)
                        Text("KŌ \(ko.id) OF 72").font(Face.label(8)).tracking(1.2).foregroundStyle(Ink.mute)
                    }
                    Spacer(minLength: 0)
                }
            default:
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .top) {
                        Text(entry.date.formatted(.dateTime.day()))
                            .font(Face.head(52)).foregroundStyle(Ink.vermilion).printed()
                        Spacer()
                        VerticalKanji(text: ko.kanji, size: 12, color: Ink.indigo)
                    }
                    Spacer(minLength: 0)
                    Text(ko.english).font(Face.text(14)).foregroundStyle(Ink.sumi).lineLimit(3)
                }
            }
        }
        .containerBackground(for: .widget) {
            if family == .accessoryRectangular || family == .accessoryInline { Color.clear } else { Paper() }
        }
    }
}
