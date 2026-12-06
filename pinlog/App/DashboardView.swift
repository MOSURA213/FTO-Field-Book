import SwiftUI

struct DashboardView: View {
    @EnvironmentObject var store: TrackerStore
    @State private var editing: Compound?
    @State private var addingNew = false
    @State private var logging: Compound?

    var body: some View {
        NavigationStack {
            ScrollView {
                if store.data.activeCompounds.isEmpty {
                    emptyState
                } else {
                    VStack(spacing: 12) {
                        ForEach(store.data.compoundsByDue) { c in
                            CompoundCard(compound: c, data: store.data,
                                         onLog: { logging = c },
                                         onEdit: { editing = c })
                        }
                    }
                    .padding()
                }
                inactiveSection
            }
            .background(Palette.background)
            .navigationTitle("Pinlog")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { addingNew = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $addingNew) { CompoundEditor(compound: nil) }
            .sheet(item: $editing) { c in CompoundEditor(compound: c) }
            .sheet(item: $logging) { c in LogDoseSheet(compound: c) }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "syringe").font(.system(size: 44)).foregroundStyle(Palette.accent)
            Text("Add your first compound").font(.headline)
            Text("Set the dose, how often you take it and its half-life. Then add the Pinlog widget to your Home Screen or Lock Screen.")
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button("Add compound") { addingNew = true }.buttonStyle(.borderedProminent)
        }
        .padding(32)
    }

    @ViewBuilder private var inactiveSection: some View {
        let inactive = store.data.compounds.filter { !$0.isActive }
        if !inactive.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Paused").font(.caption).foregroundStyle(.secondary)
                ForEach(inactive) { c in
                    Button { editing = c } label: {
                        HStack {
                            Circle().fill(c.color).frame(width: 8, height: 8)
                            Text(c.name)
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption)
                        }
                        .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal)
            .padding(.bottom)
        }
    }
}

struct CompoundCard: View {
    let compound: Compound
    let data: TrackerData
    let onLog: () -> Void
    let onEdit: () -> Void

    var body: some View {
        let due = data.nextDue(for: compound)
        let last = data.lastDose(for: compound)

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Circle().fill(compound.color).frame(width: 10, height: 10)
                Text(compound.name).font(.headline)
                Spacer()
                Button(action: onEdit) { Image(systemName: "slider.horizontal.3") }
                    .foregroundStyle(.secondary)
            }

            TimelineView(.periodic(from: .now, by: 30)) { ctx in
                VStack(alignment: .leading, spacing: 6) {
                    if let due {
                        if due <= ctx.date {
                            Text("Due now").font(.title2.bold()).foregroundStyle(Palette.accent)
                            Text("Was due \(due, style: .relative) ago").font(.caption).foregroundStyle(.secondary)
                        } else {
                            Text(due, style: .relative).font(.title2.bold().monospacedDigit())
                            Text(due.formatted(.dateTime.weekday(.wide).hour().minute()))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        ProgressView(value: data.intervalProgress(for: compound, at: ctx.date))
                            .tint(compound.color)
                    } else if last == nil {
                        Text("Not logged yet").font(.title3.bold())
                    } else {
                        Text("No schedule set").font(.title3.bold())
                    }
                }
            }

            HStack {
                if let last {
                    Text("Last: \(formatAmount(last.amount, compound.unit)) · \(last.date.formatted(.dateTime.weekday().hour().minute()))")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button(action: onLog) {
                    Label("Log \(formatAmount(compound.defaultDose, compound.unit))", systemImage: "plus")
                        .font(.subheadline.bold())
                }
                .buttonStyle(.borderedProminent)
                .tint(compound.color)
                .foregroundStyle(.black)
            }
        }
        .padding()
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
    }
}

struct LogDoseSheet: View {
    @EnvironmentObject var store: TrackerStore
    @Environment(\.dismiss) private var dismiss
    let compound: Compound

    @State private var amount: Double
    @State private var date = Date.now
    @State private var note = ""

    init(compound: Compound) {
        self.compound = compound
        _amount = State(initialValue: compound.defaultDose)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Amount") {
                    HStack {
                        TextField("Amount", value: $amount, format: .number)
                            .keyboardType(.decimalPad)
                        Text(compound.unit.rawValue).foregroundStyle(.secondary)
                    }
                }
                Section("When") {
                    DatePicker("Time", selection: $date)
                }
                Section("Note") {
                    TextField("Site, batch, anything", text: $note)
                }
            }
            .navigationTitle(compound.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.update { $0.log(compoundID: compound.id, amount: amount, date: date,
                                              note: note.isEmpty ? nil : note) }
                        dismiss()
                    }
                    .disabled(amount <= 0)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
