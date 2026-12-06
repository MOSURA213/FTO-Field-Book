import SwiftUI

struct CompoundEditor: View {
    @EnvironmentObject var store: TrackerStore
    @Environment(\.dismiss) private var dismiss

    private let existing: Compound?
    @State private var name: String
    @State private var dose: Double
    @State private var unit: DoseUnit
    @State private var intervalDays: Double
    @State private var halfLifeDays: Double
    @State private var colorHex: String
    @State private var isActive: Bool
    @State private var confirmDelete = false

    init(compound: Compound?) {
        existing = compound
        _name = State(initialValue: compound?.name ?? "")
        _dose = State(initialValue: compound?.defaultDose ?? 0)
        _unit = State(initialValue: compound?.unit ?? .mg)
        _intervalDays = State(initialValue: (compound?.intervalHours ?? 0) / 24)
        _halfLifeDays = State(initialValue: (compound?.halfLifeHours ?? 0) / 24)
        _colorHex = State(initialValue: compound?.colorHex ?? Palette.swatches[0])
        _isActive = State(initialValue: compound?.isActive ?? true)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Compound") {
                    TextField("Name (e.g. Test Cyp, Reta)", text: $name)
                    HStack {
                        TextField("Usual dose", value: $dose, format: .number)
                            .keyboardType(.decimalPad)
                        Picker("", selection: $unit) {
                            ForEach(DoseUnit.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .labelsHidden()
                        .fixedSize()
                    }
                }

                Section {
                    HStack {
                        Text("Every")
                        TextField("days", value: $intervalDays, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                        Text("days").foregroundStyle(.secondary)
                    }
                    HStack(spacing: 8) {
                        ForEach([1.0, 2.0, 3.5, 7.0], id: \.self) { d in
                            Button(d == 3.5 ? "3.5" : String(Int(d))) { intervalDays = d }
                                .buttonStyle(.bordered)
                        }
                    }
                } header: {
                    Text("Schedule")
                } footer: {
                    Text("Drives the countdown. Leave at 0 for no schedule.")
                }

                Section {
                    HStack {
                        Text("Half-life")
                        TextField("days", value: $halfLifeDays, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                        Text("days").foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Level estimate")
                } footer: {
                    Text("Enter the half-life figure you go by. It is only used to draw the rough curve on the Levels tab. Leave at 0 to skip.")
                }

                Section("Color") {
                    HStack {
                        ForEach(Palette.swatches, id: \.self) { hex in
                            Circle()
                                .fill(Color(hex: hex))
                                .frame(width: 28, height: 28)
                                .overlay(Circle().stroke(.white, lineWidth: colorHex == hex ? 3 : 0))
                                .onTapGesture { colorHex = hex }
                        }
                    }
                }

                if existing != nil {
                    Section {
                        Toggle("Active", isOn: $isActive)
                        Button("Delete compound and its history", role: .destructive) { confirmDelete = true }
                    } footer: {
                        Text("Turn off Active to pause it without losing history.")
                    }
                }
            }
            .navigationTitle(existing == nil ? "New compound" : "Edit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || dose <= 0)
                }
            }
            .confirmationDialog("Delete \(name)?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let id = existing?.id {
                        store.update { d in
                            d.compounds.removeAll { $0.id == id }
                            d.doses.removeAll { $0.compoundID == id }
                        }
                    }
                    dismiss()
                }
            } message: {
                Text("This removes every logged dose for it too.")
            }
        }
    }

    private func save() {
        let c = Compound(
            id: existing?.id ?? UUID(),
            name: name.trimmingCharacters(in: .whitespaces),
            defaultDose: dose,
            unit: unit,
            intervalHours: max(intervalDays, 0) * 24,
            halfLifeHours: max(halfLifeDays, 0) * 24,
            colorHex: colorHex,
            isActive: isActive
        )
        store.update { d in
            if let i = d.compounds.firstIndex(where: { $0.id == c.id }) {
                d.compounds[i] = c
            } else {
                d.compounds.append(c)
            }
        }
        dismiss()
    }
}
