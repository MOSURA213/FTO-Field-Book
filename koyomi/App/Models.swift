import Foundation
import SwiftUI

enum EntryKind: String, Codable { case event, task, ma }

struct Entry: Codable, Identifiable, Equatable {
    var id = UUID()
    var day: Date
    var kind: EntryKind
    var title: String = ""
    var note: String = ""
    var time: Date? = nil
    var minutes: Int = 60
    var ink: String = "sumi"
    var done = false
    var letGo = false
}

struct Habit: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var ink: String = "vermilion"
    var created = Date.now
    var days: Set<String> = []

    /// Shu-Ha-Ri: follow the form, make it yours, second nature.
    var stage: (kanji: String, romaji: String, meaning: String) {
        switch days.count {
        case ..<21: return ("守", "SHU", "follow the form")
        case ..<66: return ("破", "HA", "make it yours")
        default: return ("離", "RI", "second nature")
        }
    }
}

struct Note: Codable, Identifiable, Equatable {
    var id = UUID()
    var tag: String
    var body: String
    var date = Date.now
    var ink: String = "vermilion"
}

/// What the evening ritual records for a day.
struct DayLog: Codable, Equatable {
    var focus = ""
    var moment = ""      // ichigo ichie
    var kaizen = ""      // shown the next morning
    var moved = 0
}

struct PlannerData: Codable {
    var entries: [Entry] = []
    var habits: [Habit] = []
    var notes: [Note] = []
    var logs: [String: DayLog] = [:]
    var wakingHours: Double = 16
}

extension Date {
    var dayKey: String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: self)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
    var startOfDay: Date { Calendar.current.startOfDay(for: self) }
    func adding(days: Int) -> Date { Calendar.current.date(byAdding: .day, value: days, to: self) ?? self }
}

final class PlannerStore: ObservableObject {
    @Published private(set) var data: PlannerData

    private static var url: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("koyomi.json")
    }

    init() {
        if let raw = try? Data(contentsOf: Self.url), let d = try? JSONDecoder().decode(PlannerData.self, from: raw) {
            data = d
        } else {
            data = PlannerData()
            seed()
        }
    }

    func update(_ change: (inout PlannerData) -> Void) {
        var copy = data
        change(&copy)
        data = copy
        if let raw = try? JSONEncoder().encode(copy) { try? raw.write(to: Self.url, options: .atomic) }
    }

    // MARK: Queries

    func entries(on day: Date) -> [Entry] {
        data.entries.filter { Calendar.current.isDate($0.day, inSameDayAs: day) }
            .sorted { ($0.time ?? .distantFuture) < ($1.time ?? .distantFuture) }
    }

    func schedule(on day: Date) -> [Entry] { entries(on: day).filter { $0.kind != .task } }
    func tasks(on day: Date) -> [Entry] { entries(on: day).filter { $0.kind == .task && !$0.letGo } }

    func log(_ day: Date) -> DayLog { data.logs[day.dayKey] ?? DayLog() }

    /// How full the day is: booked hours (not ma) over waking hours.
    func fullness(on day: Date) -> Double {
        let booked = schedule(on: day).filter { $0.kind == .event }.reduce(0) { $0 + $1.minutes }
        return min(1, Double(booked) / (data.wakingHours * 60))
    }

    // MARK: Changes

    func add(_ e: Entry) { update { $0.entries.append(e) } }
    func save(_ e: Entry) { update { d in if let i = d.entries.firstIndex(where: { $0.id == e.id }) { d.entries[i] = e } } }
    func delete(_ e: Entry) { update { $0.entries.removeAll { $0.id == e.id } } }

    func toggle(_ e: Entry) { update { d in if let i = d.entries.firstIndex(where: { $0.id == e.id }) { d.entries[i].done.toggle() } } }

    func letGo(_ e: Entry) { update { d in if let i = d.entries.firstIndex(where: { $0.id == e.id }) { d.entries[i].letGo = true } } }

    func moveToTomorrow(_ e: Entry) {
        update { d in
            guard let i = d.entries.firstIndex(where: { $0.id == e.id }) else { return }
            let key = d.entries[i].day.dayKey
            d.entries[i].day = d.entries[i].day.adding(days: 1)
            if let t = d.entries[i].time { d.entries[i].time = t.adding(days: 1) }
            var log = d.logs[key] ?? DayLog(); log.moved += 1; d.logs[key] = log
        }
    }

    func setLog(_ day: Date, _ change: (inout DayLog) -> Void) {
        update { d in var l = d.logs[day.dayKey] ?? DayLog(); change(&l); d.logs[day.dayKey] = l }
    }

    func toggleHabit(_ h: Habit, on day: Date) {
        update { d in
            guard let i = d.habits.firstIndex(where: { $0.id == h.id }) else { return }
            let k = day.dayKey
            if d.habits[i].days.contains(k) { d.habits[i].days.remove(k) } else { d.habits[i].days.insert(k) }
        }
    }

    // MARK: First run

    private func seed() {
        let today = Date.now.startOfDay
        func at(_ h: Int, _ m: Int = 0) -> Date { Calendar.current.date(bySettingHour: h, minute: m, second: 0, of: today) ?? today }
        data.entries = [
            Entry(day: today, kind: .event, title: "Breakfast, slowly", time: at(8), minutes: 45, ink: "vermilion"),
            Entry(day: today, kind: .ma, title: "Ma", note: "Left open on purpose", time: at(12), minutes: 180),
            Entry(day: today, kind: .task, title: "Try Koyomi for a week"),
        ]
        data.habits = [Habit(name: "Walk", ink: "vermilion"), Habit(name: "Read 20 pages", ink: "indigo")]
        data.notes = [Note(tag: "IDEA", body: "Tap the season under the date to read about it.", ink: "indigo")]
        data.logs[today.adding(days: -1).dayKey] = DayLog(kaizen: "Write tonight's kaizen in the evening ritual.")
        if let raw = try? JSONEncoder().encode(data) { try? raw.write(to: Self.url, options: .atomic) }
    }
}
