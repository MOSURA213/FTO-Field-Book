import Foundation
import SwiftUI

struct InjectionSite: Identifiable, Hashable {
    let id: String
    let name: String
    let short: String
    let route: InjectionRoute
    /// Position on the body map, 0...1 in each axis.
    let x: Double
    let y: Double
    let front: Bool
}

enum Sites {
    static let all: [InjectionSite] = [
        // IM, front
        InjectionSite(id: "delt-l", name: "Left delt", short: "L Delt", route: .im, x: 0.30, y: 0.235, front: true),
        InjectionSite(id: "delt-r", name: "Right delt", short: "R Delt", route: .im, x: 0.70, y: 0.235, front: true),
        InjectionSite(id: "pec-l", name: "Left pec", short: "L Pec", route: .im, x: 0.41, y: 0.27, front: true),
        InjectionSite(id: "pec-r", name: "Right pec", short: "R Pec", route: .im, x: 0.59, y: 0.27, front: true),
        InjectionSite(id: "quad-l", name: "Left quad", short: "L Quad", route: .im, x: 0.40, y: 0.64, front: true),
        InjectionSite(id: "quad-r", name: "Right quad", short: "R Quad", route: .im, x: 0.60, y: 0.64, front: true),
        // IM, back
        InjectionSite(id: "glute-l", name: "Left glute", short: "L Glute", route: .im, x: 0.42, y: 0.50, front: false),
        InjectionSite(id: "glute-r", name: "Right glute", short: "R Glute", route: .im, x: 0.58, y: 0.50, front: false),
        InjectionSite(id: "vg-l", name: "Left ventroglute", short: "L VG", route: .im, x: 0.34, y: 0.455, front: false),
        InjectionSite(id: "vg-r", name: "Right ventroglute", short: "R VG", route: .im, x: 0.66, y: 0.455, front: false),
        InjectionSite(id: "rdelt-l", name: "Left rear delt", short: "L R.Delt", route: .im, x: 0.30, y: 0.235, front: false),
        InjectionSite(id: "rdelt-r", name: "Right rear delt", short: "R R.Delt", route: .im, x: 0.70, y: 0.235, front: false),
        // SubQ, front
        InjectionSite(id: "abd-ul", name: "Abdomen upper left", short: "Abd UL", route: .subq, x: 0.44, y: 0.37, front: true),
        InjectionSite(id: "abd-ur", name: "Abdomen upper right", short: "Abd UR", route: .subq, x: 0.56, y: 0.37, front: true),
        InjectionSite(id: "abd-ll", name: "Abdomen lower left", short: "Abd LL", route: .subq, x: 0.44, y: 0.43, front: true),
        InjectionSite(id: "abd-lr", name: "Abdomen lower right", short: "Abd LR", route: .subq, x: 0.56, y: 0.43, front: true),
        InjectionSite(id: "thigh-l", name: "Left thigh (SubQ)", short: "L Thigh", route: .subq, x: 0.42, y: 0.74, front: true),
        InjectionSite(id: "thigh-r", name: "Right thigh (SubQ)", short: "R Thigh", route: .subq, x: 0.58, y: 0.74, front: true),
        // SubQ, back
        InjectionSite(id: "flank-l", name: "Left love handle", short: "L Flank", route: .subq, x: 0.37, y: 0.40, front: false),
        InjectionSite(id: "flank-r", name: "Right love handle", short: "R Flank", route: .subq, x: 0.63, y: 0.40, front: false),
        InjectionSite(id: "tri-l", name: "Back of left arm", short: "L Arm", route: .subq, x: 0.25, y: 0.32, front: false),
        InjectionSite(id: "tri-r", name: "Back of right arm", short: "R Arm", route: .subq, x: 0.75, y: 0.32, front: false),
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
        case .fresh: return Palette.good
        case .resting: return Palette.warn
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
