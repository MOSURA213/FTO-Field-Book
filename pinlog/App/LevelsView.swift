import SwiftUI
import Charts

struct LevelsView: View {
    @EnvironmentObject var store: TrackerStore
    @State private var selectedID: UUID?
    @State private var rangeDays = 30

    private var withHalfLife: [Compound] {
        store.data.compounds.filter { $0.halfLifeHours > 0 }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if withHalfLife.isEmpty {
                    Text("Add a half-life to a compound to see its estimated curve here.")
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(40)
                } else {
                    VStack(alignment: .leading, spacing: 16) {
                        Picker("Compound", selection: Binding(
                            get: { selectedID ?? withHalfLife.first?.id },
                            set: { selectedID = $0 })
                        ) {
                            ForEach(withHalfLife) { Text($0.name).tag(Optional($0.id)) }
                        }
                        .pickerStyle(.segmented)

                        Picker("Range", selection: $rangeDays) {
                            Text("2 wk").tag(14)
                            Text("1 mo").tag(30)
                            Text("3 mo").tag(90)
                        }
                        .pickerStyle(.segmented)

                        if let c = withHalfLife.first(where: { $0.id == (selectedID ?? withHalfLife.first?.id) }) {
                            LevelChart(compound: c, data: store.data, rangeDays: rangeDays)
                        }

                        Text("Rough estimate from your logged doses and the half-life you entered. Each dose counts in full when taken and then halves every half-life, so absorption time is ignored. The dashed part assumes you stay on schedule. Bloodwork is the real measurement.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding()
                }
            }
            .background(Palette.background)
            .navigationTitle("Levels")
        }
    }
}

struct LevelChart: View {
    let compound: Compound
    let data: TrackerData
    let rangeDays: Int

    var body: some View {
        let now = Date.now
        let start = now.addingTimeInterval(-Double(rangeDays) * 86400)
        let projectEnd = now.addingTimeInterval(Double(max(rangeDays / 3, 7)) * 86400)
        let points = LevelMath.curve(for: compound, in: data, from: start, to: now, projectUntil: projectEnd)
        let doses = data.doses(for: compound).filter { $0.date >= start }
        let current = LevelMath.level(at: now, doses: data.doses(for: compound), halfLifeHours: compound.halfLifeHours)

        VStack(alignment: .leading, spacing: 8) {
            Text("Estimated in system now").font(.caption).foregroundStyle(.secondary)
            Text(formatAmount(current, compound.unit)).font(.largeTitle.bold().monospacedDigit())

            Chart {
                ForEach(points.filter { !$0.projected }) { p in
                    AreaMark(x: .value("Time", p.date), y: .value("Level", p.value))
                        .foregroundStyle(compound.color.opacity(0.18))
                    LineMark(x: .value("Time", p.date), y: .value("Level", p.value), series: .value("Part", "past"))
                        .foregroundStyle(compound.color)
                }
                ForEach(points.filter { $0.projected }) { p in
                    LineMark(x: .value("Time", p.date), y: .value("Level", p.value), series: .value("Part", "projected"))
                        .foregroundStyle(compound.color.opacity(0.6))
                        .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 4]))
                }
                ForEach(doses) { d in
                    PointMark(x: .value("Time", d.date),
                              y: .value("Level", LevelMath.level(at: d.date, doses: data.doses(for: compound), halfLifeHours: compound.halfLifeHours)))
                        .symbolSize(30)
                        .foregroundStyle(.white)
                }
                RuleMark(x: .value("Now", now))
                    .foregroundStyle(.white.opacity(0.4))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [2, 3]))
            }
            .frame(height: 260)
            .chartYAxisLabel(compound.unit.rawValue)
        }
        .padding()
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
    }
}
