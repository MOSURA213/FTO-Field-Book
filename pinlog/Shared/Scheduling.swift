import Foundation

private let cal = Calendar.current

extension TrackerData {
    func compound(_ id: UUID) -> Compound? { compounds.first { $0.id == id } }

    var activeCompounds: [Compound] { compounds.filter(\.isActive) }

    func doses(for c: Compound, includeSkipped: Bool = false) -> [DoseEntry] {
        doses.filter { $0.compoundID == c.id && (includeSkipped || !$0.isSkipped) }.sorted { $0.date < $1.date }
    }

    func lastDose(for c: Compound) -> DoseEntry? { doses(for: c).last }

    /// Last logged or skipped entry; both count as "handled" for scheduling.
    func lastHandled(for c: Compound) -> DoseEntry? { doses(for: c, includeSkipped: true).last }

    // MARK: Cycle

    func inOnCycle(_ c: Compound, _ date: Date) -> Bool {
        let s = c.schedule
        guard s.cycleOnWeeks > 0, s.cycleOffWeeks > 0 else { return true }
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: c.startDate), to: cal.startOfDay(for: date)).day ?? 0
        if days < 0 { return true }
        let period = (s.cycleOnWeeks + s.cycleOffWeeks) * 7
        return (days % period) < s.cycleOnWeeks * 7
    }

    private func at(_ day: Date, _ c: Compound) -> Date {
        cal.date(bySettingHour: c.schedule.hour, minute: c.schedule.minute, second: 0, of: day) ?? day
    }

    private func matchesDay(_ c: Compound, _ day: Date) -> Bool {
        guard inOnCycle(c, day) else { return false }
        switch c.schedule.kind {
        case .daily: return true
        case .weekdays: return c.schedule.weekdays.contains(cal.component(.weekday, from: day))
        default: return false
        }
    }

    // MARK: Next due

    func nextDue(for c: Compound) -> Date? {
        let s = c.schedule
        switch s.kind {
        case .asNeeded:
            return nil
        case .interval:
            guard s.intervalDays > 0 else { return nil }
            var candidate: Date
            if let last = lastHandled(for: c) {
                candidate = last.date.addingTimeInterval(s.intervalDays * 86400)
            } else {
                let start = at(c.startDate, c)
                candidate = start
            }
            // Skip forward over off-cycle weeks.
            var guardCount = 0
            while !inOnCycle(c, candidate) && guardCount < 400 {
                candidate = candidate.addingTimeInterval(86400)
                guardCount += 1
            }
            return candidate
        case .daily, .weekdays:
            var day: Date
            if let last = lastHandled(for: c) {
                day = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: last.date))!
            } else {
                day = cal.startOfDay(for: c.startDate)
            }
            for _ in 0..<400 {
                if matchesDay(c, day) { return at(day, c) }
                day = cal.date(byAdding: .day, value: 1, to: day)!
            }
            return nil
        }
    }

    /// Upcoming due times starting at the next due date.
    func upcoming(for c: Compound, count: Int) -> [Date] {
        guard let first = nextDue(for: c) else { return [] }
        var out = [first]
        let s = c.schedule
        var cursor = first
        var guardCount = 0
        while out.count < count && guardCount < 800 {
            guardCount += 1
            switch s.kind {
            case .interval:
                cursor = cursor.addingTimeInterval(max(s.intervalDays, 0.04) * 86400)
                if inOnCycle(c, cursor) { out.append(cursor) }
            case .daily, .weekdays:
                let next = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: cursor))!
                cursor = at(next, c)
                if matchesDay(c, next) { out.append(cursor) }
            case .asNeeded:
                return out
            }
        }
        return out
    }

    func isDueToday(_ c: Compound, now: Date = .now) -> Bool {
        guard c.isActive, let due = nextDue(for: c) else { return false }
        let endOfToday = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now))!
        return due < endOfToday
    }

    func isOverdue(_ c: Compound, now: Date = .now) -> Bool {
        guard let due = nextDue(for: c) else { return false }
        return due < cal.startOfDay(for: now)
    }

    /// Doses due today (or overdue), in time order.
    func dueToday(now: Date = .now) -> [Compound] {
        activeCompounds.filter { isDueToday($0, now: now) }
            .sorted { (nextDue(for: $0) ?? .distantFuture) < (nextDue(for: $1) ?? .distantFuture) }
    }

    func loggedToday(now: Date = .now) -> [DoseEntry] {
        doses.filter { cal.isDate($0.date, inSameDayAs: now) && !$0.isSkipped }.sorted { $0.date > $1.date }
    }

    /// Active compounds sorted by next due date (unscheduled last).
    var compoundsByDue: [Compound] {
        activeCompounds.sorted { (nextDue(for: $0) ?? .distantFuture) < (nextDue(for: $1) ?? .distantFuture) }
    }

    func intervalProgress(for c: Compound, at now: Date = .now) -> Double {
        guard let last = lastHandled(for: c), let due = nextDue(for: c) else { return 0 }
        let total = due.timeIntervalSince(last.date)
        guard total > 0 else { return 1 }
        return min(max(now.timeIntervalSince(last.date) / total, 0), 1)
    }

    // MARK: Calendar

    enum DayMark { case empty, scheduled, taken, missed, partial }

    /// Status of one day across all active compounds.
    func dayMark(_ day: Date, now: Date = .now) -> DayMark {
        let start = cal.startOfDay(for: day)
        let today = cal.startOfDay(for: now)
        let taken = doses.contains { cal.isDate($0.date, inSameDayAs: start) && !$0.isSkipped }
        var expected = 0
        var hit = 0
        for c in activeCompounds {
            if scheduled(c, on: start, now: now) {
                expected += 1
                if doses.contains(where: { $0.compoundID == c.id && cal.isDate($0.date, inSameDayAs: start) }) { hit += 1 }
            }
        }
        if expected == 0 { return taken ? .taken : .empty }
        if hit >= expected { return .taken }
        if start >= today { return hit > 0 ? .partial : .scheduled }
        return hit > 0 ? .partial : .missed
    }

    /// Whether a compound was (or will be) expected on a given day.
    func scheduled(_ c: Compound, on day: Date, now: Date = .now) -> Bool {
        let start = cal.startOfDay(for: day)
        guard start >= cal.startOfDay(for: c.startDate) else { return false }
        switch c.schedule.kind {
        case .asNeeded: return false
        case .daily, .weekdays: return matchesDay(c, start)
        case .interval:
            if start < cal.startOfDay(for: now) {
                // Past: a day counts as scheduled if a dose was logged then, or if it was overdue then.
                return doses.contains { $0.compoundID == c.id && cal.isDate($0.date, inSameDayAs: start) }
            }
            let end = cal.date(byAdding: .day, value: 1, to: start)!
            return upcoming(for: c, count: 60).contains { $0 >= start && $0 < end }
                || (cal.isDate(start, inSameDayAs: now) && isOverdue(c, now: now))
        }
    }

    // MARK: Adherence

    /// Share of expected doses taken in the last `days` days (0...1), nil if nothing was expected.
    func adherence(days: Int = 30, now: Date = .now) -> Double? {
        var expected = 0.0
        var taken = 0.0
        let windowStart = cal.date(byAdding: .day, value: -days, to: cal.startOfDay(for: now))!
        for c in activeCompounds {
            let from = max(windowStart, cal.startOfDay(for: c.startDate))
            guard from < now else { continue }
            let logged = Double(doses.filter { $0.compoundID == c.id && !$0.isSkipped && $0.date >= from && $0.date <= now }.count)
            switch c.schedule.kind {
            case .asNeeded:
                continue
            case .interval:
                let spanDays = now.timeIntervalSince(from) / 86400
                let exp = max(1, (spanDays / max(c.schedule.intervalDays, 0.04)).rounded(.down))
                expected += exp
                taken += min(logged, exp)
            case .daily, .weekdays:
                var day = from
                var exp = 0.0
                while day < cal.startOfDay(for: now) {
                    if matchesDay(c, day) { exp += 1 }
                    day = cal.date(byAdding: .day, value: 1, to: day)!
                }
                expected += exp
                taken += min(logged, exp)
            }
        }
        return expected > 0 ? taken / expected : nil
    }

    /// Consecutive days, counting back from yesterday (and today if done), with no missed dose.
    func streakDays(now: Date = .now) -> Int {
        var count = 0
        var day = cal.startOfDay(for: now)
        if dayMark(day, now: now) == .taken { count += 1 }
        for _ in 0..<365 {
            day = cal.date(byAdding: .day, value: -1, to: day)!
            if let earliest = compounds.map(\.startDate).min(), day < cal.startOfDay(for: earliest) { break }
            switch dayMark(day, now: now) {
            case .missed, .partial: return count
            case .taken: count += 1
            case .empty, .scheduled: count += 1
            }
        }
        return count
    }

    // MARK: Vials

    func activeVial(for c: Compound) -> Vial? {
        vials.filter { $0.compoundID == c.id && !$0.isFinished && $0.remainingAmount > 0 }
            .sorted { $0.openedDate < $1.openedDate }.first
    }

    func stock(for c: Compound) -> Double {
        vials.filter { $0.compoundID == c.id && !$0.isFinished }.reduce(0) { $0 + max($1.remainingAmount, 0) }
    }

    /// Estimated date the current stock runs out on schedule.
    func runOutDate(for c: Compound) -> Date? {
        var left = stock(for: c)
        guard left > 0 else { return nil }
        for d in upcoming(for: c, count: 400) {
            left -= c.dose(on: d)
            if left < 0 { return d }
        }
        return nil
    }

    func dosesLeft(for c: Compound) -> Int? {
        let s = stock(for: c)
        let d = c.dose(on: .now)
        guard s > 0, d > 0 else { return vials.contains { $0.compoundID == c.id } ? 0 : nil }
        return Int((s / d).rounded(.down))
    }

    func concentration(for c: Compound) -> Double? {
        if let v = activeVial(for: c), v.concentration > 0 { return v.concentration }
        return c.concentration
    }

    func syringeUnits(for c: Compound, dose: Double) -> Double? {
        guard c.kind.isInjectable, let conc = concentration(for: c), conc > 0 else { return nil }
        return dose / conc * 100
    }

    // MARK: Logging

    /// Logs a dose: picks the next site and takes it out of the open vial.
    mutating func log(compoundID: UUID, amount: Double? = nil, date: Date = .now, note: String? = nil,
                      siteID: String? = nil, useSuggestedSite: Bool = true) {
        guard let c = compound(compoundID) else { return }
        let dose = amount ?? c.dose(on: date)
        var site = siteID
        if site == nil, useSuggestedSite, c.kind.isInjectable, c.rotateSites {
            site = suggestedSite(for: c)?.id
        }
        var vialID: UUID? = nil
        if let v = activeVial(for: c), let i = vials.firstIndex(where: { $0.id == v.id }) {
            vials[i].remainingAmount = max(0, vials[i].remainingAmount - dose)
            vialID = v.id
            if vials[i].remainingAmount <= 0.0001 { vials[i].isFinished = true }
        }
        doses.append(DoseEntry(compoundID: compoundID, amount: dose, date: date, note: note, siteID: site, vialID: vialID))
    }

    mutating func skip(compoundID: UUID, date: Date = .now) {
        doses.append(DoseEntry(compoundID: compoundID, amount: 0, date: date, note: "Skipped", skipped: true))
    }

    /// Removes a dose and puts its amount back in the vial it came from.
    mutating func deleteDose(_ id: UUID) {
        guard let d = doses.first(where: { $0.id == id }) else { return }
        if let vid = d.vialID, let i = vials.firstIndex(where: { $0.id == vid }), !d.isSkipped {
            vials[i].remainingAmount = min(vials[i].totalAmount, vials[i].remainingAmount + d.amount)
            vials[i].isFinished = false
        }
        doses.removeAll { $0.id == id }
    }
}

extension Date {
    var relativeDayLabel: String {
        if Calendar.current.isDateInToday(self) { return "Today" }
        if Calendar.current.isDateInTomorrow(self) { return "Tomorrow" }
        if Calendar.current.isDateInYesterday(self) { return "Yesterday" }
        return formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }
}
