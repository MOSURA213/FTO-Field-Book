import Foundation
import SwiftUI

// MARK: - Basic enums

enum DoseUnit: String, Codable, CaseIterable, Identifiable {
    case mg, mcg, iu = "IU", ml = "mL"
    var id: String { rawValue }
}

enum CompoundKind: String, Codable, CaseIterable, Identifiable {
    case oil, peptide, glp1, oral, other
    var id: String { rawValue }

    var label: String {
        switch self {
        case .oil: return "Oil injectable"
        case .peptide: return "Peptide"
        case .glp1: return "GLP-1 / incretin"
        case .oral: return "Oral"
        case .other: return "Other"
        }
    }

    var isInjectable: Bool { self != .oral }
    var defaultRoute: InjectionRoute { self == .oil ? .im : .subq }
    var symbol: String {
        switch self {
        case .oil: return "drop.fill"
        case .peptide: return "testtube.2"
        case .glp1: return "syringe.fill"
        case .oral: return "pills.fill"
        case .other: return "circle.hexagongrid.fill"
        }
    }
}

enum InjectionRoute: String, Codable, CaseIterable, Identifiable {
    case im, subq
    var id: String { rawValue }
    var label: String { self == .im ? "Intramuscular (IM)" : "Subcutaneous (SubQ)" }
    var short: String { self == .im ? "IM" : "SubQ" }
}

enum SyringeSize: Double, Codable, CaseIterable, Identifiable {
    case ml1 = 1.0, ml05 = 0.5, ml03 = 0.3, ml3 = 3.0
    var id: Double { rawValue }
    var label: String {
        switch self {
        case .ml1: return "1 mL · 100 units"
        case .ml05: return "0.5 mL · 50 units"
        case .ml03: return "0.3 mL · 30 units"
        case .ml3: return "3 mL"
        }
    }
    /// U-100 insulin syringes: 100 units per mL.
    var units: Double { rawValue * 100 }
    var showsUnits: Bool { self != .ml3 }
}

// MARK: - Schedule

enum ScheduleKind: String, Codable, CaseIterable, Identifiable {
    case interval, weekdays, daily, asNeeded
    var id: String { rawValue }
    var label: String {
        switch self {
        case .interval: return "Every X days"
        case .weekdays: return "Set days"
        case .daily: return "Daily"
        case .asNeeded: return "As needed"
        }
    }
}

struct Schedule: Codable, Hashable {
    var kind: ScheduleKind = .interval
    var intervalDays: Double = 7
    /// Calendar weekdays, 1 = Sunday ... 7 = Saturday.
    var weekdays: [Int] = [2, 5]
    var hour: Int = 8
    var minute: Int = 0
    /// Cycling: on for N weeks, off for M weeks. 0/0 = continuous.
    var cycleOnWeeks: Int = 0
    var cycleOffWeeks: Int = 0

    var summary: String {
        let base: String
        switch kind {
        case .interval:
            let d = intervalDays
            if d == 7 { base = "Weekly" }
            else if d == 1 { base = "Daily" }
            else if d == 3.5 { base = "Twice weekly (E3.5D)" }
            else { base = "Every \(d.clean) days" }
        case .weekdays:
            let names = Calendar.current.shortWeekdaySymbols
            base = weekdays.sorted().map { names[$0 - 1] }.joined(separator: " · ")
        case .daily: base = "Daily"
        case .asNeeded: base = "As needed"
        }
        if cycleOnWeeks > 0 && cycleOffWeeks > 0 {
            return "\(base) · \(cycleOnWeeks) on / \(cycleOffWeeks) off"
        }
        return base
    }
}

struct TitrationStep: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    /// Week number (1-based) from the protocol start date when this dose begins.
    var startWeek: Int
    var dose: Double
}

// MARK: - Compound

struct Compound: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var kind: CompoundKind = .oil
    var unit: DoseUnit = .mg
    var defaultDose: Double
    var schedule: Schedule = Schedule()
    var halfLifeHours: Double = 0
    var tmaxHours: Double = 0
    var colorHex: String
    var isActive: Bool = true
    var startDate: Date = Calendar.current.startOfDay(for: .now)
    var titration: [TitrationStep] = []
    /// Amount per mL in the dose unit (for oils and reconstituted vials). nil = unknown.
    var concentration: Double? = nil
    var syringe: SyringeSize = .ml1
    var route: InjectionRoute = .im
    var rotateSites: Bool = true
    /// Sites to rotate through; empty = every site for the route.
    var siteIDs: [String] = []
    var reminders: Bool = true
    var notes: String = ""

    var color: Color { Color(hex: colorHex) }

    init(id: UUID = UUID(), name: String, kind: CompoundKind, unit: DoseUnit, defaultDose: Double,
         schedule: Schedule, halfLifeHours: Double, tmaxHours: Double, colorHex: String) {
        self.id = id
        self.name = name
        self.kind = kind
        self.unit = unit
        self.defaultDose = defaultDose
        self.schedule = schedule
        self.halfLifeHours = halfLifeHours
        self.tmaxHours = tmaxHours
        self.colorHex = colorHex
        self.route = kind.defaultRoute
    }

    private enum LegacyKeys: String, CodingKey { case intervalHours }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        kind = try c.decodeIfPresent(CompoundKind.self, forKey: .kind) ?? .oil
        unit = try c.decodeIfPresent(DoseUnit.self, forKey: .unit) ?? .mg
        defaultDose = try c.decodeIfPresent(Double.self, forKey: .defaultDose) ?? 0
        if let s = try c.decodeIfPresent(Schedule.self, forKey: .schedule) {
            schedule = s
        } else {
            // v1 stored only an interval in hours.
            let legacy = try decoder.container(keyedBy: LegacyKeys.self)
            let hours = try legacy.decodeIfPresent(Double.self, forKey: .intervalHours) ?? 0
            var s = Schedule()
            if hours > 0 { s.intervalDays = hours / 24 } else { s.kind = .asNeeded }
            schedule = s
        }
        halfLifeHours = try c.decodeIfPresent(Double.self, forKey: .halfLifeHours) ?? 0
        tmaxHours = try c.decodeIfPresent(Double.self, forKey: .tmaxHours) ?? 0
        colorHex = try c.decodeIfPresent(String.self, forKey: .colorHex) ?? Palette.swatches[0]
        isActive = try c.decodeIfPresent(Bool.self, forKey: .isActive) ?? true
        startDate = try c.decodeIfPresent(Date.self, forKey: .startDate) ?? Calendar.current.startOfDay(for: .now)
        titration = try c.decodeIfPresent([TitrationStep].self, forKey: .titration) ?? []
        concentration = try c.decodeIfPresent(Double.self, forKey: .concentration)
        syringe = try c.decodeIfPresent(SyringeSize.self, forKey: .syringe) ?? .ml1
        route = try c.decodeIfPresent(InjectionRoute.self, forKey: .route) ?? kind.defaultRoute
        rotateSites = try c.decodeIfPresent(Bool.self, forKey: .rotateSites) ?? true
        siteIDs = try c.decodeIfPresent([String].self, forKey: .siteIDs) ?? []
        reminders = try c.decodeIfPresent(Bool.self, forKey: .reminders) ?? true
        notes = try c.decodeIfPresent(String.self, forKey: .notes) ?? ""
    }

    /// Dose for a given date, following titration steps when present.
    func dose(on date: Date) -> Double {
        guard !titration.isEmpty else { return defaultDose }
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: startDate),
                                                   to: Calendar.current.startOfDay(for: date)).day ?? 0
        let week = max(days, 0) / 7 + 1
        let step = titration.sorted { $0.startWeek < $1.startWeek }.last { $0.startWeek <= week }
        return step?.dose ?? defaultDose
    }

    func currentWeek(at date: Date = .now) -> Int {
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: startDate),
                                                   to: Calendar.current.startOfDay(for: date)).day ?? 0
        return max(days, 0) / 7 + 1
    }

    /// mL to draw for a dose, if concentration is known.
    func volume(for dose: Double) -> Double? {
        guard kind.isInjectable, let conc = concentration, conc > 0 else { return nil }
        return dose / conc
    }

    func syringeUnits(for dose: Double) -> Double? {
        volume(for: dose).map { $0 * 100 }
    }
}

// MARK: - Logs

struct DoseEntry: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var compoundID: UUID
    var amount: Double
    var date: Date
    var note: String?
    var siteID: String?
    var vialID: UUID?
    var skipped: Bool?

    var isSkipped: Bool { skipped ?? false }
}

struct Vial: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var compoundID: UUID
    var label: String = ""
    /// Total amount in the compound's dose unit.
    var totalAmount: Double
    var remainingAmount: Double
    /// Liquid volume in mL (water added, or oil volume).
    var volumeML: Double
    var openedDate: Date = .now
    var expiryDate: Date?
    var cost: Double?
    var isFinished: Bool = false

    var concentration: Double { volumeML > 0 ? totalAmount / volumeML : 0 }
    var fractionLeft: Double { totalAmount > 0 ? max(0, min(1, remainingAmount / totalAmount)) : 0 }
}

struct LabResult: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var date: Date
    var marker: String
    var value: Double
    var unit: String
}

struct CheckIn: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var date: Date
    var weight: Double?
    var energy: Int?
    var mood: Int?
    var libido: Int?
    var sleep: Int?
    var sides: [String] = []
    var note: String = ""
}

struct AppSettings: Codable, Hashable {
    var weightUnit: String = "lb"
    var appLock: Bool = false
    var remindersEnabled: Bool = true
    var followUpNudge: Bool = true
    var lowStockDoses: Int = 3
}

// MARK: - Root

struct TrackerData: Codable {
    var compounds: [Compound] = []
    var doses: [DoseEntry] = []
    var vials: [Vial] = []
    var labs: [LabResult] = []
    var checkIns: [CheckIn] = []
    var settings: AppSettings = AppSettings()

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        compounds = try c.decodeIfPresent([Compound].self, forKey: .compounds) ?? []
        doses = try c.decodeIfPresent([DoseEntry].self, forKey: .doses) ?? []
        vials = try c.decodeIfPresent([Vial].self, forKey: .vials) ?? []
        labs = try c.decodeIfPresent([LabResult].self, forKey: .labs) ?? []
        checkIns = try c.decodeIfPresent([CheckIn].self, forKey: .checkIns) ?? []
        settings = try c.decodeIfPresent(AppSettings.self, forKey: .settings) ?? AppSettings()
    }
}

// MARK: - Formatting helpers

extension Double {
    var clean: String {
        let f = NumberFormatter()
        f.maximumFractionDigits = 2
        f.minimumFractionDigits = 0
        return f.string(from: NSNumber(value: self)) ?? "\(self)"
    }
}

extension Double {
    var oneDecimal: String { String(format: "%.1f", self) }
    var threeDecimal: String { String(format: "%.3f", self) }
}

func formatAmount(_ value: Double, _ unit: DoseUnit) -> String {
    "\(value.clean) \(unit.rawValue)"
}

extension Color {
    init(hex: String) {
        let s = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        self.init(red: Double((v >> 16) & 0xFF) / 255,
                  green: Double((v >> 8) & 0xFF) / 255,
                  blue: Double(v & 0xFF) / 255)
    }
}

enum Palette {
    private static var t: ThemeColors { ThemeStore.current.colors }
    static var background: Color { Color(hex: t.bg) }
    static var card: Color { Color(hex: t.card) }
    static var cardHigh: Color { Color(hex: t.cardHigh) }
    static var line: Color { Color(hex: t.line) }
    static var stroke: Color { Color(hex: t.line).opacity(0.7) }
    static var cream: Color { Color(hex: t.ink) }
    static var sub: Color { Color(hex: t.sub) }
    static var accent: Color { Color(hex: t.accent) }
    static var good: Color { Color(hex: t.ink) }
    static var warn: Color { Color(hex: t.warn) }
    static var bad: Color { Color(hex: t.bad) }
    static var healing: Color { Color(hex: t.healing) }
    static var track: Color { Color(hex: t.track) }
    static var second: Color { Color(hex: t.second) }
    static var tint: Color { Color(hex: t.tint) }
    static let swatches = ["F2836B", "E8B04A", "F6E9D7", "D9573B", "7FB7C9", "9FC9A0", "C9A0DC", "FF8A5B", "B08D57", "7E8F82"]
}
