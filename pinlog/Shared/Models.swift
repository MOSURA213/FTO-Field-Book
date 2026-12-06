import Foundation
import SwiftUI

enum DoseUnit: String, Codable, CaseIterable, Identifiable {
    case mg, mcg, iu = "IU", ml = "mL"
    var id: String { rawValue }
}

struct Compound: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var defaultDose: Double
    var unit: DoseUnit
    /// How often you take it, in hours (0 = no schedule).
    var intervalHours: Double
    /// Half-life you enter, in hours (0 = no level estimate).
    var halfLifeHours: Double
    var colorHex: String
    var isActive: Bool = true

    var color: Color { Color(hex: colorHex) }
}

struct DoseEntry: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var compoundID: UUID
    var amount: Double
    var date: Date
    var note: String?
}

struct TrackerData: Codable {
    var compounds: [Compound] = []
    var doses: [DoseEntry] = []
}

extension TrackerData {
    func compound(_ id: UUID) -> Compound? {
        compounds.first { $0.id == id }
    }

    func doses(for compound: Compound) -> [DoseEntry] {
        doses.filter { $0.compoundID == compound.id }.sorted { $0.date < $1.date }
    }

    func lastDose(for compound: Compound) -> DoseEntry? {
        doses(for: compound).last
    }

    func nextDue(for compound: Compound) -> Date? {
        guard compound.intervalHours > 0, let last = lastDose(for: compound) else { return nil }
        return last.date.addingTimeInterval(compound.intervalHours * 3600)
    }

    /// 0...1 share of the current interval that has passed.
    func intervalProgress(for compound: Compound, at now: Date = .now) -> Double {
        guard compound.intervalHours > 0, let last = lastDose(for: compound) else { return 0 }
        let elapsed = now.timeIntervalSince(last.date) / (compound.intervalHours * 3600)
        return min(max(elapsed, 0), 1)
    }

    var activeCompounds: [Compound] { compounds.filter(\.isActive) }

    /// Active compounds, never-logged ones first, then soonest due.
    var compoundsByDue: [Compound] {
        activeCompounds.sorted { a, b in
            let da = nextDue(for: a) ?? .distantPast
            let db = nextDue(for: b) ?? .distantPast
            return da < db
        }
    }

    mutating func log(compoundID: UUID, amount: Double? = nil, date: Date = .now, note: String? = nil) {
        guard let c = compound(compoundID) else { return }
        doses.append(DoseEntry(compoundID: compoundID, amount: amount ?? c.defaultDose, date: date, note: note))
    }
}

func formatAmount(_ value: Double, _ unit: DoseUnit) -> String {
    let f = NumberFormatter()
    f.maximumFractionDigits = 2
    f.minimumFractionDigits = 0
    return "\(f.string(from: NSNumber(value: value)) ?? "\(value)") \(unit.rawValue)"
}

func formatInterval(hours: Double) -> String {
    guard hours > 0 else { return "No schedule" }
    let days = hours / 24
    if days == 1 { return "Daily" }
    if days == 7 { return "Weekly" }
    if days >= 1 {
        let d = (days * 10).rounded() / 10
        return "Every \(d.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(d)) : String(d)) days"
    }
    return "Every \(Int(hours.rounded())) hr"
}

extension Color {
    init(hex: String) {
        let s = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        self.init(
            red: Double((v >> 16) & 0xFF) / 255,
            green: Double((v >> 8) & 0xFF) / 255,
            blue: Double(v & 0xFF) / 255
        )
    }
}

enum Palette {
    static let background = Color(hex: "121214")
    static let card = Color(hex: "1E1E22")
    static let accent = Color(hex: "FF6A2B")
    static let swatches = ["FF6A2B", "3DD6C6", "F5C542", "8C7CFF", "FF4D6D", "6CCB5F", "4DA3FF", "E0E0E0"]
}
