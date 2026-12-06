import Foundation

struct LevelPoint: Identifiable {
    let date: Date
    let value: Double
    let projected: Bool
    var id: Date { date }
}

/// Rough estimate: each dose counts in full when taken and then halves every half-life.
/// It ignores absorption time, so real peaks come later and lower. It is a picture, not a lab value.
enum LevelMath {
    static func level(at t: Date, doses: [DoseEntry], halfLifeHours: Double) -> Double {
        guard halfLifeHours > 0 else { return 0 }
        return doses.reduce(0) { sum, d in
            let hours = t.timeIntervalSince(d.date) / 3600
            guard hours >= 0 else { return sum }
            return sum + d.amount * pow(0.5, hours / halfLifeHours)
        }
    }

    /// Future doses if the schedule keeps going at the default dose.
    static func projectedDoses(for c: Compound, in data: TrackerData, until end: Date) -> [DoseEntry] {
        guard c.intervalHours > 0, var next = data.nextDue(for: c) else { return [] }
        var result: [DoseEntry] = []
        if next < .now { next = .now }
        while next <= end, result.count < 500 {
            result.append(DoseEntry(compoundID: c.id, amount: c.defaultDose, date: next))
            next = next.addingTimeInterval(c.intervalHours * 3600)
        }
        return result
    }

    static func curve(for c: Compound, in data: TrackerData, from start: Date, to end: Date, projectUntil: Date?, points: Int = 240) -> [LevelPoint] {
        let real = data.doses(for: c)
        let now = Date.now
        let future = projectUntil.map { projectedDoses(for: c, in: data, until: $0) } ?? []
        let finalEnd = max(end, projectUntil ?? end)
        let step = finalEnd.timeIntervalSince(start) / Double(max(points - 1, 1))
        var out: [LevelPoint] = []
        for i in 0..<points {
            let t = start.addingTimeInterval(Double(i) * step)
            let isFuture = t > now
            let doses = isFuture ? real + future : real
            out.append(LevelPoint(date: t, value: level(at: t, doses: doses, halfLifeHours: c.halfLifeHours), projected: isFuture))
        }
        return out
    }
}
