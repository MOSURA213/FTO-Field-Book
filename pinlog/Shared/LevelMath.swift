import Foundation

struct LevelPoint: Identifiable {
    let date: Date
    let value: Double
    let projected: Bool
    var id: Double { date.timeIntervalSince1970 }
}

/// Estimate of how much of each dose is active, using a one-compartment model with
/// first-order absorption (time to peak) and elimination (half-life).
/// It's a picture to help you see your schedule, not a lab value.
enum LevelMath {
    /// Absorption rate that gives the requested time to peak for a given elimination rate.
    static func absorptionRate(ke: Double, tmax: Double) -> Double? {
        guard tmax > 0, ke > 0 else { return nil }
        // tmax(ka) = ln(ka/ke)/(ka-ke) falls from 1/ke (ka -> ke) toward 0 as ka grows.
        if tmax >= 1 / ke { return ke * 1.0001 }
        var lo = ke * 1.0001
        var hi = ke * 10000
        for _ in 0..<80 {
            let mid = (lo + hi) / 2
            let t = log(mid / ke) / (mid - ke)
            if t > tmax { lo = mid } else { hi = mid }
        }
        return (lo + hi) / 2
    }

    static func level(at t: Date, doses: [DoseEntry], halfLifeHours: Double, tmaxHours: Double) -> Double {
        guard halfLifeHours > 0 else { return 0 }
        let ke = log(2) / halfLifeHours
        let ka = absorptionRate(ke: ke, tmax: tmaxHours)
        return doses.reduce(0) { sum, d in
            guard !d.isSkipped else { return sum }
            let h = t.timeIntervalSince(d.date) / 3600
            guard h >= 0 else { return sum }
            if let ka {
                let v = d.amount * ka / (ka - ke) * (exp(-ke * h) - exp(-ka * h))
                return sum + max(v, 0)
            }
            return sum + d.amount * exp(-ke * h)
        }
    }

    static func level(for c: Compound, in data: TrackerData, at t: Date, projectUntil: Date? = nil) -> Double {
        var doses = data.doses(for: c)
        if let end = projectUntil, t > .now { doses += projectedDoses(for: c, in: data, until: end) }
        return level(at: t, doses: doses, halfLifeHours: c.halfLifeHours, tmaxHours: c.tmaxHours)
    }

    static func projectedDoses(for c: Compound, in data: TrackerData, until end: Date) -> [DoseEntry] {
        data.upcoming(for: c, count: 300)
            .filter { $0 <= end }
            .map { DoseEntry(compoundID: c.id, amount: c.dose(on: $0), date: max($0, .now)) }
    }

    static func curve(for c: Compound, in data: TrackerData, from start: Date, to end: Date, points: Int = 260) -> [LevelPoint] {
        let real = data.doses(for: c)
        let future = projectedDoses(for: c, in: data, until: end)
        let now = Date.now
        let step = end.timeIntervalSince(start) / Double(max(points - 1, 1))
        return (0..<points).map { i in
            let t = start.addingTimeInterval(Double(i) * step)
            let isFuture = t > now
            let v = level(at: t, doses: isFuture ? real + future : real, halfLifeHours: c.halfLifeHours, tmaxHours: c.tmaxHours)
            return LevelPoint(date: t, value: v, projected: isFuture)
        }
    }

    struct Stats { let current: Double; let peak: Double; let trough: Double }

    /// Peak and trough over the next two dosing intervals if you stay on schedule.
    static func stats(for c: Compound, in data: TrackerData) -> Stats? {
        guard c.halfLifeHours > 0 else { return nil }
        let now = Date.now
        let span = max(c.schedule.intervalDays, 7) * 2 * 86400
        let pts = curve(for: c, in: data, from: now, to: now.addingTimeInterval(span), points: 200)
        guard let peak = pts.map(\.value).max(), let trough = pts.map(\.value).min() else { return nil }
        return Stats(current: level(at: now, doses: data.doses(for: c), halfLifeHours: c.halfLifeHours, tmaxHours: c.tmaxHours),
                     peak: peak, trough: trough)
    }
}
