import Foundation
import WidgetKit

enum AppGroup {
    static let id = "group.com.mosurabeats.pinlog"
}

/// One JSON file in the shared App Group folder, read by both the app and the widgets.
enum TrackerFile {
    static var url: URL {
        let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: AppGroup.id)
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("tracker.json")
    }

    static func load() -> TrackerData {
        guard let raw = try? Data(contentsOf: url) else { return TrackerData() }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode(TrackerData.self, from: raw)) ?? TrackerData()
    }

    static func save(_ data: TrackerData) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let raw = try? encoder.encode(data) {
            try? raw.write(to: url, options: .atomic)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }
}
