import SwiftUI

struct VialsView: View {
    @EnvironmentObject var store: TrackerStore
    @State private var addingFor: Compound?
    @State private var showCalc = false

    var body: some View {
        let data = store.data
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Button { showCalc = true } label: {
                        HStack {
                            Image(systemName: "function").font(.title3).foregroundStyle(Palette.accent)
                            VStack(alignment: .leading) {
                                Text("Reconstitution calculator").font(.headline)
                                Text("Vial + water + dose → units to draw").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                        }
                        .card()
                    }
                    .buttonStyle(.plain)

                    let injectables = data.compounds.filter { c in c.kind != .oral || data.vials.contains(where: { v in v.compoundID == c.id }) }
                    if injectables.isEmpty {
                        Text("Add compounds to your stack, then track vials here.").foregroundStyle(.secondary).card()
                    }
                    ForEach(injectables) { c in
                        CompoundInventory(compound: c, onAdd: { addingFor = c })
                    }
                }
                .padding()
            }
            .background(Palette.background)
            .navigationTitle("Vials")
            .sheet(item: $addingFor) { c in AddVialSheet(compound: c) }
            .sheet(isPresented: $showCalc) { NavigationStack { ReconCalculator() } }
        }
    }
}

struct CompoundInventory: View {
    @EnvironmentObject var store: TrackerStore
    let compound: Compound
    let onAdd: () -> Void
    @State private var showFinished = false

    var body: some View {
        let data = store.data
        let c = compound
        let vials = data.vials.filter { $0.compoundID == c.id }
        let open = vials.filter { !$0.isFinished }.sorted { $0.openedDate < $1.openedDate }
        let done = vials.filter(\.isFinished)

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Circle().fill(c.color).frame(width: 10, height: 10)
                Text(c.name).font(.headline)
                Spacer()
                Button(action: onAdd) { Label("Vial", systemImage: "plus").font(.caption.bold()) }.buttonStyle(.bordered)
            }
            if open.isEmpty {
                Text("No open vials.").font(.subheadline).foregroundStyle(.secondary)
            } else {
                HStack(spacing: 16) {
                    stat("In stock", formatAmount(data.stock(for: c), c.unit))
                    if let left = data.dosesLeft(for: c) { stat("Doses left", "\(left)") }
                    if let out = data.runOutDate(for: c) { stat("Runs out", out.formatted(.dateTime.month(.abbreviated).day())) }
                }
                ForEach(open) { v in VialRow(vial: v, compound: c) }
            }
            if !done.isEmpty {
                DisclosureGroup("\(done.count) finished", isExpanded: $showFinished) {
                    ForEach(done) { v in VialRow(vial: v, compound: c).opacity(0.5) }
                }
                .font(.caption).foregroundStyle(.secondary)
            }
        }
        .card()
    }

    private func stat(_ t: String, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(t).font(.caption2).foregroundStyle(.secondary)
            Text(v).font(.subheadline.bold().monospacedDigit())
        }
    }
}

struct VialRow: View {
    @EnvironmentObject var store: TrackerStore
    let vial: Vial
    let compound: Compound
    @State private var editing = false

    var body: some View {
        let v = vial
        let expired = v.expiryDate.map { $0 < .now } ?? false
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(v.label.isEmpty ? "Opened \(v.openedDate.formatted(date: .abbreviated, time: .omitted))" : v.label)
                    .font(.subheadline.weight(.medium))
                Spacer()
                Text("\(formatAmount(v.remainingAmount, compound.unit)) / \(formatAmount(v.totalAmount, compound.unit))")
                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.08))
                    Capsule().fill(v.fractionLeft < 0.2 ? Palette.warn : compound.color).frame(width: g.size.width * v.fractionLeft)
                }
            }
            .frame(height: 8)
            HStack(spacing: 6) {
                Pill(text: "\(v.concentration.clean) \(compound.unit.rawValue)/mL")
                if let e = v.expiryDate { Pill(text: expired ? "Expired" : "Exp \(e.formatted(.dateTime.month(.abbreviated).day()))", color: expired ? Palette.bad : .white.opacity(0.6)) }
                if let cost = v.cost, v.totalAmount > 0 {
                    let perDose = cost / v.totalAmount * compound.dose(on: .now)
                    Pill(text: "\(perDose.formatted(.currency(code: Locale.current.currency?.identifier ?? "USD"))) / dose")
                }
            }
        }
        .contentShape(Rectangle())
        .contextMenu {
            Button(v.isFinished ? "Mark as open" : "Mark finished", systemImage: "checkmark.circle") {
                store.update { d in if let i = d.vials.firstIndex(where: { $0.id == v.id }) { d.vials[i].isFinished.toggle() } }
            }
            Button("Edit", systemImage: "pencil") { editing = true }
            Button("Delete", systemImage: "trash", role: .destructive) {
                store.update { d in d.vials.removeAll { $0.id == v.id } }
            }
        }
        .sheet(isPresented: $editing) { AddVialSheet(compound: compound, existing: v) }
    }
}

struct AddVialSheet: View {
    @EnvironmentObject var store: TrackerStore
    @Environment(\.dismiss) private var dismiss
    let compound: Compound
    var existing: Vial? = nil

    @State private var powder = true
    @State private var amount: Double?
    @State private var water: Double?
    @State private var concentration: Double?
    @State private var volume: Double?
    @State private var remaining: Double?
    @State private var label = ""
    @State private var opened = Date.now
    @State private var hasExpiry = false
    @State private var expiry = Calendar.current.date(byAdding: .day, value: 28, to: .now)!
    @State private var cost: Double?

    var body: some View {
        let c = compound
        NavigationStack {
            Form {
                Section {
                    Picker("Vial type", selection: $powder) {
                        Text("Powder (mix with water)").tag(true)
                        Text("Pre-mixed / oil").tag(false)
                    }
                    .pickerStyle(.segmented)
                    if powder {
                        row("Amount in vial", $amount, c.unit.rawValue)
                        row("Water added", $water, "mL")
                    } else {
                        row("Concentration", $concentration, "\(c.unit.rawValue)/mL")
                        row("Volume", $volume, "mL")
                    }
                    if existing != nil { row("Remaining", $remaining, c.unit.rawValue) }
                } footer: {
                    if let conc = currentConc, conc > 0 {
                        let dose = c.dose(on: .now)
                        Text("\(conc.clean) \(c.unit.rawValue)/mL · \(formatAmount(dose, c.unit)) = \((dose / conc * 100).clean) units (\((dose / conc).clean) mL) · about \(Int((total / max(dose, 0.0001)).rounded(.down))) doses")
                    }
                }
                Section {
                    TextField("Label (optional)", text: $label)
                    DatePicker("Opened", selection: $opened, displayedComponents: .date)
                    Toggle("Expiry date", isOn: $hasExpiry)
                    if hasExpiry { DatePicker("Expires", selection: $expiry, displayedComponents: .date) }
                    row("Cost", $cost, Locale.current.currency?.identifier ?? "USD")
                }
            }
            .navigationTitle(existing == nil ? "Add vial" : "Edit vial")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).bold().disabled(total <= 0 || vol <= 0) }
            }
            .onAppear(perform: load)
        }
    }

    private var vol: Double { powder ? (water ?? 0) : (volume ?? 0) }
    private var total: Double { powder ? (amount ?? 0) : (concentration ?? 0) * (volume ?? 0) }
    private var currentConc: Double? { vol > 0 ? total / vol : nil }

    private func row(_ title: String, _ value: Binding<Double?>, _ unit: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField("—", value: value, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(maxWidth: 100)
            Text(unit).foregroundStyle(.secondary).frame(minWidth: 40, alignment: .leading)
        }
    }

    private func load() {
        guard let v = existing else {
            powder = compound.kind != .oil
            return
        }
        powder = compound.kind != .oil
        amount = v.totalAmount
        water = v.volumeML
        concentration = v.concentration
        volume = v.volumeML
        remaining = v.remainingAmount
        label = v.label
        opened = v.openedDate
        hasExpiry = v.expiryDate != nil
        if let e = v.expiryDate { expiry = e }
        cost = v.cost
    }

    private func save() {
        let t = total
        var v = existing ?? Vial(compoundID: compound.id, totalAmount: t, remainingAmount: t, volumeML: vol)
        let used = (existing?.totalAmount ?? t) - (existing?.remainingAmount ?? t)
        v.totalAmount = t
        v.volumeML = vol
        v.remainingAmount = remaining ?? max(t - used, 0)
        v.label = label
        v.openedDate = opened
        v.expiryDate = hasExpiry ? expiry : nil
        v.cost = cost
        let saved = v
        let conc = t / vol
        store.update { d in
            if let i = d.vials.firstIndex(where: { $0.id == saved.id }) { d.vials[i] = saved } else { d.vials.append(saved) }
            if let ci = d.compounds.firstIndex(where: { $0.id == saved.compoundID }) { d.compounds[ci].concentration = conc }
        }
        dismiss()
    }
}

struct ReconCalculator: View {
    @Environment(\.dismiss) private var dismiss
    @State private var vialAmount: Double? = 10
    @State private var vialUnit: DoseUnit = .mg
    @State private var water: Double? = 2
    @State private var dose: Double? = 2
    @State private var doseUnit: DoseUnit = .mg
    @State private var syringe: SyringeSize = .ml1

    var body: some View {
        let conc = concentrationInDoseUnit
        let ml = conc.map { (dose ?? 0) / $0 }
        let units = ml.map { $0 * 100 }
        Form {
            Section("Vial") {
                HStack {
                    Text("Peptide in vial")
                    Spacer()
                    TextField("—", value: $vialAmount, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(maxWidth: 80)
                    Picker("", selection: $vialUnit) { Text("mg").tag(DoseUnit.mg); Text("mcg").tag(DoseUnit.mcg); Text("IU").tag(DoseUnit.iu) }
                        .labelsHidden().fixedSize()
                }
                HStack {
                    Text("Water added")
                    Spacer()
                    TextField("—", value: $water, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(maxWidth: 80)
                    Text("mL").foregroundStyle(.secondary)
                }
            }
            Section("Dose") {
                HStack {
                    Text("Dose")
                    Spacer()
                    TextField("—", value: $dose, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(maxWidth: 80)
                    Picker("", selection: $doseUnit) { Text("mg").tag(DoseUnit.mg); Text("mcg").tag(DoseUnit.mcg); Text("IU").tag(DoseUnit.iu) }
                        .labelsHidden().fixedSize()
                }
                Picker("Syringe", selection: $syringe) {
                    ForEach(SyringeSize.allCases.filter(\.showsUnits)) { Text($0.label).tag($0) }
                }
            }
            Section("Result") {
                if let units, let ml, let conc, units.isFinite {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Draw \(units.clean) units").font(.title2.bold())
                        Text("\(ml.clean) mL · \(conc.clean) \(doseUnit.rawValue)/mL").foregroundStyle(.secondary)
                        SyringeView(units: units, capacity: syringe.units, color: Palette.accent).frame(height: 36)
                        if units > syringe.units { Text("That's more than this syringe holds.").font(.caption).foregroundStyle(Palette.warn) }
                        if let total = vialAmountInDoseUnit, let d = dose, d > 0 {
                            Text("About \(Int((total / d).rounded(.down))) doses per vial").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                } else {
                    Text(mismatch ? "IU can't be converted to mg/mcg. Use the same kind of unit for vial and dose." : "Fill in the vial and dose.")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Calculator")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
    }

    private var mismatch: Bool { (vialUnit == .iu) != (doseUnit == .iu) }

    private var vialAmountInDoseUnit: Double? {
        guard let a = vialAmount, !mismatch else { return nil }
        if vialUnit == doseUnit { return a }
        if vialUnit == .mg && doseUnit == .mcg { return a * 1000 }
        if vialUnit == .mcg && doseUnit == .mg { return a / 1000 }
        return a
    }

    private var concentrationInDoseUnit: Double? {
        guard let total = vialAmountInDoseUnit, let w = water, w > 0, total > 0 else { return nil }
        return total / w
    }
}
