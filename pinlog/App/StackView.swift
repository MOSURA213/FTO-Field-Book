import SwiftUI

struct StackView: View {
    @EnvironmentObject var store: TrackerStore
    @State private var adding = false
    @State private var editing: Compound?

    var body: some View {
        let data = store.data
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if data.compounds.isEmpty {
                        Text("No compounds yet. Tap + to add one from the library or make your own.")
                            .foregroundStyle(.secondary).card()
                    }
                    let active = data.compounds.filter(\.isActive)
                    let paused = data.compounds.filter { !$0.isActive }
                    if !active.isEmpty { SectionTitle("Active") }
                    ForEach(active) { c in
                        Button { editing = c } label: { CompoundRow(compound: c) }.buttonStyle(.plain)
                    }
                    if !paused.isEmpty { SectionTitle("Paused") }
                    ForEach(paused) { c in
                        Button { editing = c } label: { CompoundRow(compound: c).opacity(0.55) }.buttonStyle(.plain)
                    }
                    if !active.isEmpty { weeklyTotals(active) }
                }
                .padding()
            }
            .background(Palette.background)
            .navigationTitle("Stack")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { adding = true } label: { Image(systemName: "plus.circle.fill").font(.title3) }
                }
            }
            .sheet(isPresented: $adding) { PresetPicker() }
            .sheet(item: $editing) { c in CompoundEditor(compound: c, isNew: false) }
        }
    }

    private func weeklyTotals(_ list: [Compound]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle("Per week on schedule")
            VStack(spacing: 6) {
                ForEach(list.filter { $0.schedule.kind != .asNeeded }) { c in
                    HStack {
                        Circle().fill(c.color).frame(width: 8, height: 8)
                        Text(c.name).font(.subheadline)
                        Spacer()
                        Text(formatAmount(weekly(c), c.unit)).font(.subheadline.weight(.semibold).monospacedDigit())
                    }
                }
            }
            .card(padding: 14)
        }
    }

    private func weekly(_ c: Compound) -> Double {
        let dose = c.dose(on: .now)
        switch c.schedule.kind {
        case .interval: return dose * 7 / max(c.schedule.intervalDays, 0.04)
        case .daily: return dose * 7
        case .weekdays: return dose * Double(c.schedule.weekdays.count)
        case .asNeeded: return 0
        }
    }
}

struct CompoundRow: View {
    @EnvironmentObject var store: TrackerStore
    let compound: Compound

    var body: some View {
        let data = store.data
        let c = compound
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(c.color.opacity(0.18)).frame(width: 44, height: 44)
                Image(systemName: c.kind.symbol).foregroundStyle(c.color)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(c.name).font(.headline)
                Text("\(formatAmount(c.dose(on: .now), c.unit)) · \(c.schedule.summary)").font(.caption).foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    if let due = data.nextDue(for: c), c.isActive {
                        Pill(text: "Next \(due.relativeDayLabel)", color: data.isOverdue(c) ? Palette.bad : c.color)
                    }
                    if let left = data.dosesLeft(for: c) {
                        Pill(text: "\(left) doses in stock", color: left <= data.settings.lowStockDoses ? Palette.warn : .white.opacity(0.6))
                    }
                }
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
        }
        .card(padding: 14)
    }
}

struct PresetPicker: View {
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var chosen: Compound?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        chosen = Compound(name: "", kind: .oil, unit: .mg, defaultDose: 0, schedule: Schedule(),
                                          halfLifeHours: 0, tmaxHours: 0, colorHex: Palette.swatches.randomElement()!)
                    } label: {
                        Label("Custom compound", systemImage: "square.and.pencil")
                    }
                }
                ForEach(Presets.groups.indices, id: \.self) { gi in
                    let group = Presets.groups[gi]
                    let items = group.1.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }
                    if !items.isEmpty {
                        Section(group.0) {
                            ForEach(items) { p in
                                Button { chosen = make(p) } label: {
                                    HStack {
                                        Circle().fill(Color(hex: p.colorHex)).frame(width: 10, height: 10)
                                        Text(p.name).foregroundStyle(.primary)
                                        Spacer()
                                        if p.halfLifeDays > 0 {
                                            Text("t½ \(halfLifeText(p.halfLifeDays))").font(.caption).foregroundStyle(.secondary)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                Section {
                    Text("Half-life and time-to-peak values are typical published estimates, used only for the level chart. Edit them to whatever you go by.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .searchable(text: $search, prompt: "Search compounds")
            .navigationTitle("Add compound")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .sheet(item: $chosen, onDismiss: { dismiss() }) { c in CompoundEditor(compound: c, isNew: true) }
        }
    }

    private func halfLifeText(_ days: Double) -> String {
        days >= 1 ? "\(days.clean) d" : "\((days * 24).clean) h"
    }

    private func make(_ p: CompoundPreset) -> Compound {
        var s = Schedule()
        switch p.kind {
        case .glp1: s.kind = .interval; s.intervalDays = 7
        case .oil: s.kind = .interval; s.intervalDays = 3.5
        case .peptide, .oral, .other: s.kind = .daily
        }
        var c = Compound(name: p.name, kind: p.kind, unit: p.unit, defaultDose: 0, schedule: s,
                         halfLifeHours: p.halfLifeDays * 24, tmaxHours: p.tmaxHours, colorHex: p.colorHex)
        c.syringe = p.kind == .oil ? .ml1 : .ml05
        return c
    }
}
