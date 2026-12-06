import Foundation
import WidgetKit
import UserNotifications

enum AppGroup {
    static let id = "group.com.mosurabeats.pinlog"
}

/// One JSON file in the shared App Group folder, read by the app, the widgets and the intents.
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
            try? raw.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
        WidgetCenter.shared.reloadAllTimelines()
        Reminders.reschedule(data)
    }
}

enum Reminders {
    static let category = "PINLOG_DOSE"
    static let prefix = "pinlog."

    static func registerCategories() {
        let log = UNNotificationAction(identifier: "LOG", title: "Log dose", options: [])
        let skip = UNNotificationAction(identifier: "SKIP", title: "Skip this one", options: [.destructive])
        let cat = UNNotificationCategory(identifier: category, actions: [log, skip], intentIdentifiers: [], options: [])
        UNUserNotificationCenter.current().setNotificationCategories([cat])
    }

    static func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func reschedule(_ data: TrackerData) {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { pending in
            let ours = pending.map(\.identifier).filter { $0.hasPrefix(prefix) }
            center.removePendingNotificationRequests(withIdentifiers: ours)
            guard data.settings.remindersEnabled else { return }

            var requests: [UNNotificationRequest] = []
            let now = Date.now
            for c in data.activeCompounds where c.reminders {
                for (i, due) in data.upcoming(for: c, count: 3).enumerated() {
                    let dose = c.dose(on: due)
                    var body = formatAmount(dose, c.unit)
                    if let units = data.syringeUnits(for: c, dose: dose), c.syringe.showsUnits {
                        body += " · draw \(Int(units.rounded())) units"
                    }
                    if i == 0, c.kind.isInjectable, c.rotateSites, let site = data.suggestedSite(for: c) {
                        body += " · \(site.name)"
                    }
                    if due > now {
                        requests.append(request(id: "\(prefix)\(c.id.uuidString).\(Int(due.timeIntervalSince1970))",
                                                title: "\(c.name) is due", body: body, at: due, compound: c))
                    }
                    if i == 0, data.settings.followUpNudge {
                        let follow = due.addingTimeInterval(3600)
                        if follow > now {
                            requests.append(request(id: "\(prefix)follow.\(c.id.uuidString)",
                                                    title: "Still need to log \(c.name)?", body: body, at: follow, compound: c))
                        }
                    }
                }
            }
            for r in requests.sorted(by: { triggerDate($0) < triggerDate($1) }).prefix(60) {
                center.add(r)
            }
        }
    }

    private static func triggerDate(_ r: UNNotificationRequest) -> Date {
        (r.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate() ?? .distantFuture
    }

    private static func request(id: String, title: String, body: String, at date: Date, compound c: Compound) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.categoryIdentifier = category
        content.userInfo = ["compoundID": c.id.uuidString]
        content.threadIdentifier = c.id.uuidString
        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        return UNNotificationRequest(identifier: id, content: content,
                                     trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false))
    }

    /// Handles the Log / Skip buttons on a reminder.
    static func handle(actionIdentifier: String, userInfo: [AnyHashable: Any]) {
        guard let idString = userInfo["compoundID"] as? String, let id = UUID(uuidString: idString) else { return }
        var data = TrackerFile.load()
        guard data.compound(id) != nil else { return }
        switch actionIdentifier {
        case "LOG": data.log(compoundID: id)
        case "SKIP": data.skip(compoundID: id)
        default: return
        }
        TrackerFile.save(data)
    }
}
