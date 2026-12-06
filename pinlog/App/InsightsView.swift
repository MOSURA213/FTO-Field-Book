import SwiftUI
import Charts

struct InsightsView: View {
    @EnvironmentObject var store: TrackerStore
    @State private var tab = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Picker("", selection: $tab) {
                        Text("Levels").tag(0)
                        Text("Adherence").tag(1)
                        Text("Body").tag(2)
                        Text("Labs").tag(3)
                    }
                    .pickerStyle(.segmented)
                    switch tab {
                    case 0: LevelsPanel()
                    case 1: AdherencePanel()
                    case 2: BodyPanel()
                    default: LabsPanel()
                    }
                }
                .padding()
            }
            .background { AppBackground() }
            .navigationTitle("Insights")
        }
    }
}

// MARK: - Levels

struct LevelsPanel: View {
    @EnvironmentObject var store: TrackerStore
    @State private var selectedID: UUID?
    @State private var rangeDays = 30
    @State private var stackMode = false

    var body: some View {
        let data = store.data
        let withHL = data.compounds.filter { $0.halfLifeHours > 0 && ($0.isActive || !data.doses(for: $0).isEmpty) }
        VStack(alignment: .leading, spacing: 14) {
            if withHL.isEmpty {
                Text("Add a half-life to a compound (or pick one from the library) to see its estimated curve.")
                    .foregroundStyle(.secondary).card()
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        chip("Stack", color: Palette.accent, on: stackMode) { stackMode = true }
                        ForEach(withHL) { c in
                            chip(c.name, color: c.color, on: !stackMode && (selectedID ?? withHL.first?.id) == c.id) {
                                stackMode = false
                                selectedID = c.id
                            }
                        }
                    }
                }
                Picker("Range", selection: $rangeDays) {
                    Text("2W").tag(14)
                    Text("1M").tag(30)
                    Text("3M").tag(90)
                    Text("6M").tag(180)
                }
                .pickerStyle(.segmented)

                if stackMode {
                    StackChart(compounds: withHL, rangeDays: rangeDays)
                } else if let c = withHL.first(where: { $0.id == (selectedID ?? withHL.first?.id) }) {
                    SingleLevelChart(compound: c, rangeDays: rangeDays)
                }

                Text("Estimated with a one-compartment model from your logged doses, the half-life and the time to peak. The dashed part assumes you stay on schedule. Bloodwork is the real measurement.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func chip(_ title: String, color: Color, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.caption.weight(.semibold))
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(on ? color.opacity(0.25) : Palette.card, in: Capsule())
                .overlay(Capsule().stroke(on ? color : Palette.stroke))
                .foregroundStyle(on ? color : .secondary)
        }
        .buttonStyle(.plain)
    }
}

struct SingleLevelChart: View {
    @EnvironmentObject var store: TrackerStore
    let compound: Compound
    let rangeDays: Int

    private func printStat(_ label: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            MonoLabel(label)
            Text(value).font(Typeface.display(32)).foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    var body: some View {
        let data = store.data
        let c = compound
        let now = Date.now
        let start = now.addingTimeInterval(-Double(rangeDays) * 86400)
        let end = now.addingTimeInterval(Double(max(rangeDays / 3, 7)) * 86400)
        let pts = LevelMath.curve(for: c, in: data, from: start, to: end)
        let doses = data.doses(for: c).filter { $0.date >= start }
        let stats = LevelMath.stats(for: c, in: data)
        let labMarker = c.kind == .oil ? data.labs.filter { $0.marker == "Total T" && $0.date >= start } : []

        let pr = Typeface.isPrint
        let lineColor = pr ? Palette.cream : c.color
        VStack(alignment: .leading, spacing: 12) {
            if pr {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 0) {
                        MonoLabel("in your system now")
                        Text((stats?.current ?? 0).oneDecimal)
                            .font(Typeface.display(110)).foregroundStyle(Palette.second)
                            .lineLimit(1).minimumScaleFactor(0.5)
                        Text("\(c.unit.rawValue.uppercased()) ESTIMATED").font(Typeface.label(10)).tracking(1.2)
                    }
                    Spacer()
                    VerticalJP(text: "血中濃度", size: 13)
                }
                if let s = stats, s.peak > 0 {
                    HStack(alignment: .top, spacing: 0) {
                        printStat("peak", s.peak.oneDecimal, Palette.second)
                        printStat("low", s.trough.oneDecimal, Palette.second)
                        printStat("swing", "\(Int(((s.peak - s.trough) / s.peak * 100).rounded()))%", Palette.accent)
                    }
                    .padding(.top, 8)
                }
            } else {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Active now (est.)").font(.caption).foregroundStyle(.secondary)
                    Text(formatAmount(stats?.current ?? 0, c.unit)).font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                }
                Spacer()
                if let s = stats, s.peak > 0 {
                    VStack(alignment: .trailing, spacing: 4) {
                        Text("Peak \(formatAmount(s.peak, c.unit))").font(.caption.weight(.semibold))
                        Text("Trough \(formatAmount(s.trough, c.unit))").font(.caption.weight(.semibold))
                        Text("Swing \(Int(((s.peak - s.trough) / s.peak * 100).rounded()))%").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            }

            Chart {
                ForEach(pts.filter { !$0.projected }) { p in
                    AreaMark(x: .value("Time", p.date), y: .value("Level", p.value))
                        .foregroundStyle(pr
                            ? AnyShapeStyle(Palette.second.opacity(0.55))
                            : AnyShapeStyle(.linearGradient(colors: [c.color.opacity(0.35), c.color.opacity(0.02)], startPoint: .top, endPoint: .bottom)))
                    LineMark(x: .value("Time", p.date), y: .value("Level", p.value), series: .value("Part", "past"))
                        .foregroundStyle(lineColor).interpolationMethod(.monotone)
                        .lineStyle(StrokeStyle(lineWidth: pr ? 2.5 : 2))
                }
                ForEach(pts.filter(\.projected)) { p in
                    LineMark(x: .value("Time", p.date), y: .value("Level", p.value), series: .value("Part", "projected"))
                        .foregroundStyle(pr ? Palette.accent : c.color.opacity(0.6))
                        .lineStyle(StrokeStyle(lineWidth: 2, dash: pr ? [1, 5] : [5, 4]))
                }
                if !pr {
                    ForEach(doses) { d in
                        RuleMark(x: .value("Dose", d.date))
                            .foregroundStyle(.white.opacity(0.08))
                    }
                    RuleMark(x: .value("Now", now))
                        .foregroundStyle(.white.opacity(0.5))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [2, 3]))
                        .annotation(position: .top, alignment: .leading) { Text("now").font(.caption2).foregroundStyle(.secondary) }
                } else if let cur = stats?.current {
                    PointMark(x: .value("Now", now), y: .value("Level", cur))
                        .foregroundStyle(Palette.accent).symbolSize(160)
                        .annotation(position: .top) { Text("今").font(Typeface.jp(12)).foregroundStyle(Palette.accent) }
                }
            }
            .chartYAxis(pr ? .hidden : .automatic)
            .chartYAxisLabel(c.unit.rawValue)
            .frame(height: 240)

            if !labMarker.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Total T labs in this range").font(.caption.bold()).foregroundStyle(.secondary)
                    ForEach(labMarker) { l in
                        Text("\(l.date.formatted(date: .abbreviated, time: .omitted)): \(l.value.clean) \(l.unit)").font(.caption)
                    }
                }
            }
        }
        .card()
    }
}

struct StackChart: View {
    @EnvironmentObject var store: TrackerStore
    let compounds: [Compound]
    let rangeDays: Int

    var body: some View {
        let data = store.data
        let now = Date.now
        let start = now.addingTimeInterval(-Double(rangeDays) * 86400)
        let end = now.addingTimeInterval(Double(max(rangeDays / 3, 7)) * 86400)
        let series: [StackSeries] = compounds.map { c in
            let pts = LevelMath.curve(for: c, in: data, from: start, to: end, points: 180)
            return StackSeries(compound: c, points: pts, peak: max(pts.map(\.value).max() ?? 1, 0.0001))
        }

        VStack(alignment: .leading, spacing: 10) {
            Text("Each compound as % of its own peak in this range").font(.caption).foregroundStyle(.secondary)
            Chart {
                ForEach(series) { item in
                    ForEach(item.points) { p in
                        LineMark(x: .value("Time", p.date), y: .value("% of peak", p.value / item.peak * 100),
                                 series: .value("Compound", item.compound.name))
                            .foregroundStyle(item.compound.color)
                            .lineStyle(StrokeStyle(lineWidth: 2, dash: p.projected ? [4, 3] : []))
                            .interpolationMethod(.monotone)
                    }
                }
                RuleMark(x: .value("Now", now)).foregroundStyle(.white.opacity(0.5)).lineStyle(StrokeStyle(lineWidth: 1, dash: [2, 3]))
            }
            .chartYScale(domain: 0...105)
            .frame(height: 240)
            HStack { ForEach(compounds) { c in HStack(spacing: 4) { Circle().fill(c.color).frame(width: 8, height: 8); Text(c.name).font(.caption2) } } }
        }
        .card()
    }
}

struct StackSeries: Identifiable {
    let compound: Compound
    let points: [LevelPoint]
    let peak: Double
    var id: UUID { compound.id }
}

struct WeightPoint: Identifiable {
    let date: Date
    let value: Double
    var id: Date { date }
}

// MARK: - Adherence

struct AdherencePanel: View {
    @EnvironmentObject var store: TrackerStore
    @State private var month = Calendar.current.dateInterval(of: .month, for: .now)!.start

    var body: some View {
        let data = store.data
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                StatTile(title: "30 days", value: data.adherence(days: 30).map { "\(Int(($0 * 100).rounded()))%" } ?? "—", caption: "adherence", color: Palette.good)
                StatTile(title: "90 days", value: data.adherence(days: 90).map { "\(Int(($0 * 100).rounded()))%" } ?? "—", caption: "adherence", color: Palette.good)
                StatTile(title: "Streak", value: "\(data.streakDays())", caption: "days", color: Palette.accent)
            }
            MonthCalendar(month: $month)
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle("Doses logged · last 30 days")
                ForEach(data.compounds) { c in
                    let n = data.doses(for: c).filter { $0.date > Date.now.addingTimeInterval(-30 * 86400) }.count
                    if n > 0 {
                        HStack {
                            Circle().fill(c.color).frame(width: 8, height: 8)
                            Text(c.name).font(.subheadline)
                            Spacer()
                            Text("\(n)").font(.subheadline.bold().monospacedDigit())
                        }
                    }
                }
            }
            .card()
        }
    }
}

struct MonthCalendar: View {
    @EnvironmentObject var store: TrackerStore
    @Binding var month: Date

    var body: some View {
        let cal = Calendar.current
        let range = cal.range(of: .day, in: .month, for: month)!
        let firstWeekday = cal.component(.weekday, from: month)
        let offset = (firstWeekday - cal.firstWeekday + 7) % 7
        let days: [Date?] = Array(repeating: nil, count: offset) + range.map { cal.date(byAdding: .day, value: $0 - 1, to: month)! }
        let symbols = (0..<7).map { cal.veryShortWeekdaySymbols[(cal.firstWeekday - 1 + $0) % 7] }

        VStack(spacing: 10) {
            HStack {
                Button { month = cal.date(byAdding: .month, value: -1, to: month)! } label: { Image(systemName: "chevron.left") }
                Spacer()
                Text(month.formatted(.dateTime.month(.wide).year())).font(.headline)
                Spacer()
                Button { month = cal.date(byAdding: .month, value: 1, to: month)! } label: { Image(systemName: "chevron.right") }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach(0..<7, id: \.self) { i in Text(symbols[i]).font(.caption2.bold()).foregroundStyle(.secondary) }
                ForEach(0..<days.count, id: \.self) { i in
                    if let d = days[i] {
                        let mark = store.data.dayMark(d)
                        Text(d.formatted(.dateTime.day()))
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 34)
                            .background(fill(mark), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(cal.isDateInToday(d) ? Palette.accent : .clear, lineWidth: 1.5))
                    } else {
                        Color.clear.frame(minHeight: 34)
                    }
                }
            }
            HStack(spacing: 12) {
                legend("Taken", Palette.good)
                legend("Partial", Palette.warn)
                legend("Missed", Palette.bad)
                legend("Planned", .white.opacity(0.25))
            }
            .font(.caption2).foregroundStyle(.secondary)
        }
        .card()
    }

    private func fill(_ m: TrackerData.DayMark) -> Color {
        switch m {
        case .empty: return Palette.cardHigh.opacity(0.5)
        case .scheduled: return .white.opacity(0.12)
        case .taken: return Palette.good.opacity(0.45)
        case .partial: return Palette.warn.opacity(0.45)
        case .missed: return Palette.bad.opacity(0.45)
        }
    }

    private func legend(_ t: String, _ c: Color) -> some View {
        HStack(spacing: 4) { RoundedRectangle(cornerRadius: 3).fill(c).frame(width: 10, height: 10); Text(t) }
    }
}

// MARK: - Body

struct BodyPanel: View {
    @EnvironmentObject var store: TrackerStore
    @State private var checkingIn = false

    var body: some View {
        let data = store.data
        let weights = data.checkIns.compactMap { ci in ci.weight.map { WeightPoint(date: ci.date, value: $0) } }.sorted { $0.date < $1.date }
        let recent = data.checkIns.filter { $0.date > Date.now.addingTimeInterval(-30 * 86400) }

        VStack(alignment: .leading, spacing: 14) {
            Button { checkingIn = true } label: {
                Label("Daily check-in", systemImage: "plus").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent).controlSize(.large)

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Weight").font(.headline)
                    Spacer()
                    if let last = weights.last { Text("\(last.value.clean) \(data.settings.weightUnit)").font(.headline.monospacedDigit()) }
                }
                if weights.count >= 2 {
                    let first = weights.first!.value, last = weights.last!.value
                    Text("\(last - first >= 0 ? "+" : "")\((last - first).clean) \(data.settings.weightUnit) since \(weights.first!.date.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption).foregroundStyle(.secondary)
                    Chart(weights) { w in
                        LineMark(x: .value("Date", w.date), y: .value("Weight", w.value)).interpolationMethod(.monotone).foregroundStyle(Palette.accent)
                        PointMark(x: .value("Date", w.date), y: .value("Weight", w.value)).foregroundStyle(Palette.accent).symbolSize(20)
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .frame(height: 180)
                } else {
                    Text("Log weight in a couple of check-ins to see the trend.").font(.caption).foregroundStyle(.secondary)
                }
            }
            .card()

            if !recent.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("30-day averages").font(.headline)
                    HStack(spacing: 10) {
                        avg("Energy", recent.compactMap(\.energy))
                        avg("Mood", recent.compactMap(\.mood))
                        avg("Libido", recent.compactMap(\.libido))
                        avg("Sleep", recent.compactMap(\.sleep))
                    }
                    let sides = Dictionary(grouping: recent.flatMap(\.sides), by: { $0 }).mapValues(\.count).sorted { $0.value > $1.value }
                    if !sides.isEmpty {
                        Text("Side effects logged").font(.caption.bold()).foregroundStyle(.secondary).padding(.top, 4)
                        FlowRow(items: sides.map { "\($0.key) ×\($0.value)" })
                    }
                }
                .card()
            }

            if !data.checkIns.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(data.checkIns.sorted { $0.date > $1.date }.prefix(10)) { ci in
                        HStack {
                            Text(ci.date.formatted(date: .abbreviated, time: .omitted)).font(.subheadline)
                            Spacer()
                            if let w = ci.weight { Text("\(w.clean) \(data.settings.weightUnit)").font(.subheadline.monospacedDigit()) }
                            if let e = ci.energy { Pill(text: "E\(e)") }
                            if let l = ci.libido { Pill(text: "L\(l)") }
                        }
                        .padding(.vertical, 8)
                        .contextMenu {
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                store.update { d in d.checkIns.removeAll { $0.id == ci.id } }
                            }
                        }
                    }
                }
                .card(padding: 14)
            }
        }
        .sheet(isPresented: $checkingIn) { CheckInSheet() }
    }

    private func avg(_ title: String, _ vals: [Int]) -> some View {
        VStack(spacing: 2) {
            Text(vals.isEmpty ? "—" : String(format: "%.1f", Double(vals.reduce(0, +)) / Double(vals.count)))
                .font(.title3.bold().monospacedDigit())
            Text(title).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Palette.cardHigh, in: RoundedRectangle(cornerRadius: 12))
    }
}

struct FlowRow: View {
    let items: [String]
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack { ForEach(items, id: \.self) { Pill(text: $0) } }
        }
    }
}

struct CheckInSheet: View {
    @EnvironmentObject var store: TrackerStore
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date.now
    @State private var weight: Double?
    @State private var energy = 3
    @State private var mood = 3
    @State private var libido = 3
    @State private var sleep = 3
    @State private var sides: Set<String> = []
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    HStack {
                        Text("Weight")
                        Spacer()
                        TextField("—", value: $weight, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        Text(store.data.settings.weightUnit).foregroundStyle(.secondary)
                    }
                }
                Section("How you feel (1–5)") {
                    rating("Energy", $energy)
                    rating("Mood", $mood)
                    rating("Libido", $libido)
                    rating("Sleep", $sleep)
                }
                Section("Side effects") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 100))], spacing: 8) {
                        ForEach(SideEffects.common, id: \.self) { s in
                            let on = sides.contains(s)
                            Button(s) { if on { sides.remove(s) } else { sides.insert(s) } }
                                .font(.caption).buttonStyle(.bordered).tint(on ? Palette.accent : .gray)
                        }
                    }
                }
                Section("Note") { TextField("Anything else", text: $note, axis: .vertical) }
            }
            .navigationTitle("Check-in")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let ci = CheckIn(date: date, weight: weight, energy: energy, mood: mood, libido: libido, sleep: sleep,
                                         sides: Array(sides).sorted(), note: note)
                        store.update { $0.checkIns.append(ci) }
                        dismiss()
                    }
                    .bold()
                }
            }
        }
    }

    private func rating(_ title: String, _ value: Binding<Int>) -> some View {
        HStack {
            Text(title)
            Spacer()
            ForEach(1...5, id: \.self) { i in
                Button { value.wrappedValue = i } label: {
                    Circle().fill(i <= value.wrappedValue ? Palette.accent : Color.white.opacity(0.12)).frame(width: 22, height: 22)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Labs

struct LabsPanel: View {
    @EnvironmentObject var store: TrackerStore
    @State private var adding = false
    @State private var marker: String?

    var body: some View {
        let data = store.data
        let markers = Array(Set(data.labs.map(\.marker))).sorted()
        let current = marker ?? markers.first

        VStack(alignment: .leading, spacing: 14) {
            Button { adding = true } label: { Label("Add lab result", systemImage: "plus").frame(maxWidth: .infinity) }
                .buttonStyle(.borderedProminent).controlSize(.large)

            if markers.isEmpty {
                Text("Log bloodwork to chart it over time — total T, E2, hematocrit, lipids and more.")
                    .foregroundStyle(.secondary).card()
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(markers, id: \.self) { m in
                            Button(m) { marker = m }
                                .font(.caption.weight(.semibold)).buttonStyle(.bordered)
                                .tint(m == current ? Palette.accent : .gray)
                        }
                    }
                }
                if let current {
                    let points = data.labs.filter { $0.marker == current }.sorted { $0.date < $1.date }
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(current).font(.headline)
                            Spacer()
                            if let last = points.last { Text("\(last.value.clean) \(last.unit)").font(.headline.monospacedDigit()) }
                        }
                        Chart(points) { p in
                            LineMark(x: .value("Date", p.date), y: .value(current, p.value)).foregroundStyle(Palette.accent)
                            PointMark(x: .value("Date", p.date), y: .value(current, p.value)).foregroundStyle(Palette.accent)
                        }
                        .chartYScale(domain: .automatic(includesZero: false))
                        .frame(height: 180)
                        ForEach(points.reversed()) { p in
                            HStack {
                                Text(p.date.formatted(date: .abbreviated, time: .omitted)).font(.subheadline)
                                Spacer()
                                Text("\(p.value.clean) \(p.unit)").font(.subheadline.monospacedDigit())
                            }
                            .contextMenu {
                                Button("Delete", systemImage: "trash", role: .destructive) {
                                    store.update { d in d.labs.removeAll { $0.id == p.id } }
                                }
                            }
                        }
                    }
                    .card()
                }
            }
        }
        .sheet(isPresented: $adding) { AddLabSheet() }
    }
}

struct AddLabSheet: View {
    @EnvironmentObject var store: TrackerStore
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date.now
    @State private var values: [String: Double] = [:]
    @State private var customName = ""
    @State private var customUnit = ""
    @State private var customValue: Double?

    var body: some View {
        NavigationStack {
            Form {
                Section { DatePicker("Draw date", selection: $date, displayedComponents: .date) }
                Section("Results — fill in what you have") {
                    ForEach(LabMarkers.common.indices, id: \.self) { i in
                        let m = LabMarkers.common[i]
                        HStack {
                            Text(m.0)
                            Spacer()
                            TextField("—", value: Binding(get: { values[m.0] }, set: { values[m.0] = $0 }), format: .number)
                                .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(maxWidth: 90)
                            Text(m.1).font(.caption).foregroundStyle(.secondary).frame(width: 56, alignment: .leading)
                        }
                    }
                }
                Section("Other marker") {
                    TextField("Name", text: $customName)
                    TextField("Unit", text: $customUnit)
                    TextField("Value", value: $customValue, format: .number).keyboardType(.decimalPad)
                }
            }
            .navigationTitle("Lab results")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        var new: [LabResult] = LabMarkers.common.compactMap { m in
                            values[m.0].map { LabResult(date: date, marker: m.0, value: $0, unit: m.1) }
                        }
                        if !customName.isEmpty, let v = customValue {
                            new.append(LabResult(date: date, marker: customName, value: v, unit: customUnit))
                        }
                        store.update { $0.labs.append(contentsOf: new) }
                        dismiss()
                    }
                    .bold()
                }
            }
        }
    }
}
