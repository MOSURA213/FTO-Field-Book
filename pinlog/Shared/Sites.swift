import Foundation
import SwiftUI

struct InjectionSite: Identifiable, Hashable {
    let id: String
    let name: String
    let short: String
    let route: InjectionRoute
    /// Muscle group in Anatomy.shapes this site sits on.
    let muscle: String
    /// Position in the 100 x 200 anatomy box.
    let x: Double
    let y: Double
    let front: Bool
}

enum Sites {
    static let all: [InjectionSite] = [
        InjectionSite(id: "delt-l", name: "Left delt", short: "L Delt", route: .im, muscle: "FRONT_DELTOIDS", x: 75.4, y: 43.8, front: true),
        InjectionSite(id: "pec-l", name: "Left pec", short: "L Pec", route: .im, muscle: "CHEST", x: 60.2, y: 49.9, front: true),
        InjectionSite(id: "quad-l", name: "Left quad", short: "L Quad", route: .im, muscle: "QUADRICEPS", x: 71.5, y: 132.5, front: true),
        InjectionSite(id: "thigh-l", name: "Left thigh (SubQ)", short: "L Thigh", route: .subq, muscle: "QUADRICEPS", x: 66.0, y: 113.8, front: true),
        InjectionSite(id: "abd-ul", name: "Abdomen upper left", short: "Abd UL", route: .subq, muscle: "ABS", x: 54.7, y: 72.3, front: true),
        InjectionSite(id: "abd-ll", name: "Abdomen lower left", short: "Abd LL", route: .subq, muscle: "ABS", x: 54.7, y: 90.3, front: true),
        InjectionSite(id: "flank-l", name: "Left love handle", short: "L Flank", route: .subq, muscle: "OBLIQUES", x: 63.9, y: 68.0, front: true),
        InjectionSite(id: "glute-l", name: "Left glute", short: "L Glute", route: .im, muscle: "GLUTEAL", x: 38.8, y: 114.8, front: false),
        InjectionSite(id: "vg-l", name: "Left ventroglute", short: "L VG", route: .im, muscle: "GLUTEAL", x: 31.8, y: 107.8, front: false),
        InjectionSite(id: "rdelt-l", name: "Left rear delt", short: "L R.Delt", route: .im, muscle: "BACK_DELTOIDS", x: 23.3, y: 45.0, front: false),
        InjectionSite(id: "tri-l", name: "Back of left arm", short: "L Arm", route: .subq, muscle: "TRICEPS", x: 20.7, y: 63.2, front: false),
        InjectionSite(id: "delt-r", name: "Right delt", short: "R Delt", route: .im, muscle: "FRONT_DELTOIDS", x: 24.3, y: 43.8, front: true),
        InjectionSite(id: "pec-r", name: "Right pec", short: "R Pec", route: .im, muscle: "CHEST", x: 39.3, y: 49.9, front: true),
        InjectionSite(id: "quad-r", name: "Right quad", short: "R Quad", route: .im, muscle: "QUADRICEPS", x: 39.7, y: 132.1, front: true),
        InjectionSite(id: "thigh-r", name: "Right thigh (SubQ)", short: "R Thigh", route: .subq, muscle: "QUADRICEPS", x: 32.6, y: 114.6, front: true),
        InjectionSite(id: "abd-ur", name: "Abdomen upper right", short: "Abd UR", route: .subq, muscle: "ABS", x: 45.0, y: 70.2, front: true),
        InjectionSite(id: "abd-lr", name: "Abdomen lower right", short: "Abd LR", route: .subq, muscle: "ABS", x: 45.0, y: 88.2, front: true),
        InjectionSite(id: "flank-r", name: "Right love handle", short: "R Flank", route: .subq, muscle: "OBLIQUES", x: 35.6, y: 68.1, front: true),
        InjectionSite(id: "glute-r", name: "Right glute", short: "R Glute", route: .im, muscle: "GLUTEAL", x: 61.0, y: 114.7, front: false),
        InjectionSite(id: "vg-r", name: "Right ventroglute", short: "R VG", route: .im, muscle: "GLUTEAL", x: 68.0, y: 107.7, front: false),
        InjectionSite(id: "rdelt-r", name: "Right rear delt", short: "R R.Delt", route: .im, muscle: "BACK_DELTOIDS", x: 76.8, y: 44.8, front: false),
        InjectionSite(id: "tri-r", name: "Back of right arm", short: "R Arm", route: .subq, muscle: "TRICEPS", x: 79.4, y: 63.3, front: false),
    ]

    static func site(_ id: String?) -> InjectionSite? {
        guard let id else { return nil }
        return all.first { $0.id == id }
    }

    static func sites(for route: InjectionRoute) -> [InjectionSite] { all.filter { $0.route == route } }

    /// Days a site should rest before it counts as fully recovered.
    static func restDays(_ route: InjectionRoute) -> Double { route == .im ? 7 : 3 }
}

enum SiteRest {
    case fresh, resting, sore

    var color: Color {
        switch self {
        case .fresh: return Palette.cream
        case .resting: return Color(hex: "7E8F82")
        case .sore: return Palette.bad
        }
    }

    var label: String {
        switch self {
        case .fresh: return "Rested"
        case .resting: return "Recovering"
        case .sore: return "Recent"
        }
    }
}

extension TrackerData {
    func lastUse(of siteID: String) -> Date? {
        doses.filter { $0.siteID == siteID && !$0.isSkipped }.map(\.date).max()
    }

    func rest(of site: InjectionSite, now: Date = .now) -> SiteRest {
        guard let last = lastUse(of: site.id) else { return .fresh }
        let days = now.timeIntervalSince(last) / 86400
        let full = Sites.restDays(site.route)
        if days >= full { return .fresh }
        if days >= full / 2 { return .resting }
        return .sore
    }

    func candidateSites(for c: Compound) -> [InjectionSite] {
        let pool = c.siteIDs.isEmpty ? Sites.sites(for: c.route) : c.siteIDs.compactMap { Sites.site($0) }
        return pool.isEmpty ? Sites.sites(for: c.route) : pool
    }

    /// Least recently used site in the compound's rotation.
    func suggestedSite(for c: Compound) -> InjectionSite? {
        let pool = candidateSites(for: c)
        return pool.min { a, b in
            (lastUse(of: a.id) ?? .distantPast) < (lastUse(of: b.id) ?? .distantPast)
        }
    }
}
