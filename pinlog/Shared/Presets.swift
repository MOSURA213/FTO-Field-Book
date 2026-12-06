import Foundation

/// Common compounds with typical published half-life and time-to-peak estimates.
/// These are starting points only; every value can be edited.
struct CompoundPreset: Identifiable, Hashable {
    var id: String { name }
    let name: String
    let kind: CompoundKind
    let unit: DoseUnit
    let halfLifeDays: Double
    let tmaxHours: Double
    let colorHex: String
    var group: String {
        switch kind {
        case .oil: return "Oils"
        case .peptide: return "Peptides"
        case .glp1: return "GLP-1 / incretins"
        case .oral: return "Orals & ancillaries"
        case .other: return "Other"
        }
    }
}

enum Presets {
    static let all: [CompoundPreset] = [
        // Oils
        CompoundPreset(name: "Testosterone Cypionate", kind: .oil, unit: .mg, halfLifeDays: 8, tmaxHours: 60, colorHex: "FF6A2B"),
        CompoundPreset(name: "Testosterone Enanthate", kind: .oil, unit: .mg, halfLifeDays: 4.5, tmaxHours: 36, colorHex: "FF8A4B"),
        CompoundPreset(name: "Testosterone Propionate", kind: .oil, unit: .mg, halfLifeDays: 0.8, tmaxHours: 14, colorHex: "FFAA6B"),
        CompoundPreset(name: "Testosterone Undecanoate", kind: .oil, unit: .mg, halfLifeDays: 21, tmaxHours: 168, colorHex: "E0582A"),
        CompoundPreset(name: "Nandrolone Decanoate", kind: .oil, unit: .mg, halfLifeDays: 7.5, tmaxHours: 72, colorHex: "8C7CFF"),
        CompoundPreset(name: "Trenbolone Acetate", kind: .oil, unit: .mg, halfLifeDays: 1.5, tmaxHours: 12, colorHex: "FF4D6D"),
        CompoundPreset(name: "Trenbolone Enanthate", kind: .oil, unit: .mg, halfLifeDays: 5, tmaxHours: 36, colorHex: "E0405D"),
        CompoundPreset(name: "Masteron Propionate", kind: .oil, unit: .mg, halfLifeDays: 1, tmaxHours: 12, colorHex: "4DA3FF"),
        CompoundPreset(name: "Masteron Enanthate", kind: .oil, unit: .mg, halfLifeDays: 5, tmaxHours: 36, colorHex: "3D8FE6"),
        CompoundPreset(name: "Primobolan Enanthate", kind: .oil, unit: .mg, halfLifeDays: 5, tmaxHours: 48, colorHex: "6CCB5F"),
        CompoundPreset(name: "Boldenone Undecylenate", kind: .oil, unit: .mg, halfLifeDays: 14, tmaxHours: 96, colorHex: "B08D57"),
        // GLP-1 / incretins
        CompoundPreset(name: "Retatrutide", kind: .glp1, unit: .mg, halfLifeDays: 6, tmaxHours: 24, colorHex: "3DD6C6"),
        CompoundPreset(name: "Tirzepatide", kind: .glp1, unit: .mg, halfLifeDays: 5, tmaxHours: 24, colorHex: "2FB8A9"),
        CompoundPreset(name: "Semaglutide", kind: .glp1, unit: .mg, halfLifeDays: 7, tmaxHours: 48, colorHex: "5FE3D4"),
        CompoundPreset(name: "Cagrilintide", kind: .glp1, unit: .mg, halfLifeDays: 7.5, tmaxHours: 48, colorHex: "7FEDE0"),
        // Peptides
        CompoundPreset(name: "hCG", kind: .peptide, unit: .iu, halfLifeDays: 1.4, tmaxHours: 12, colorHex: "FF8AD8"),
        CompoundPreset(name: "HGH (Somatropin)", kind: .peptide, unit: .iu, halfLifeDays: 0.125, tmaxHours: 4, colorHex: "F5C542"),
        CompoundPreset(name: "CJC-1295 with DAC", kind: .peptide, unit: .mcg, halfLifeDays: 7, tmaxHours: 24, colorHex: "E6B83A"),
        CompoundPreset(name: "CJC-1295 (no DAC)", kind: .peptide, unit: .mcg, halfLifeDays: 0.02, tmaxHours: 0.25, colorHex: "D9AE36"),
        CompoundPreset(name: "Ipamorelin", kind: .peptide, unit: .mcg, halfLifeDays: 0.083, tmaxHours: 0.5, colorHex: "CCA332"),
        CompoundPreset(name: "BPC-157", kind: .peptide, unit: .mcg, halfLifeDays: 0, tmaxHours: 0, colorHex: "6CCB5F"),
        CompoundPreset(name: "TB-500", kind: .peptide, unit: .mg, halfLifeDays: 0, tmaxHours: 0, colorHex: "5AB34F"),
        CompoundPreset(name: "GHK-Cu", kind: .peptide, unit: .mg, halfLifeDays: 0, tmaxHours: 0, colorHex: "4DA3FF"),
        CompoundPreset(name: "MOTS-c", kind: .peptide, unit: .mg, halfLifeDays: 0, tmaxHours: 0, colorHex: "8C7CFF"),
        CompoundPreset(name: "NAD+", kind: .peptide, unit: .mg, halfLifeDays: 0, tmaxHours: 0, colorHex: "E0E0E0"),
        // Orals & ancillaries
        CompoundPreset(name: "Anastrozole", kind: .oral, unit: .mg, halfLifeDays: 2, tmaxHours: 2, colorHex: "E0E0E0"),
        CompoundPreset(name: "Enclomiphene", kind: .oral, unit: .mg, halfLifeDays: 0.42, tmaxHours: 3, colorHex: "C8C8C8"),
        CompoundPreset(name: "Oxandrolone", kind: .oral, unit: .mg, halfLifeDays: 0.375, tmaxHours: 1, colorHex: "FFD166"),
    ]

    static var groups: [(String, [CompoundPreset])] {
        let order = ["Oils", "GLP-1 / incretins", "Peptides", "Orals & ancillaries"]
        return order.map { g in (g, all.filter { $0.group == g }) }
    }
}

enum LabMarkers {
    static let common: [(String, String)] = [
        ("Total T", "ng/dL"), ("Free T", "pg/mL"), ("Estradiol (E2)", "pg/mL"), ("SHBG", "nmol/L"),
        ("Hematocrit", "%"), ("Hemoglobin", "g/dL"), ("PSA", "ng/mL"), ("LH", "mIU/mL"), ("FSH", "mIU/mL"),
        ("Prolactin", "ng/mL"), ("IGF-1", "ng/mL"), ("HDL", "mg/dL"), ("LDL", "mg/dL"), ("Triglycerides", "mg/dL"),
        ("ALT", "U/L"), ("AST", "U/L"), ("Creatinine", "mg/dL"), ("eGFR", "mL/min"), ("A1c", "%"), ("Fasting glucose", "mg/dL"),
    ]
}

enum SideEffects {
    static let common = ["Acne", "Bloating", "Nausea", "Low appetite", "Night sweats", "Insomnia", "Anxiety",
                         "Irritability", "Joint pain", "PIP", "Headache", "Fatigue", "Water retention", "Reflux"]
}
