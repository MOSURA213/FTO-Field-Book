import SwiftUI

struct CompoundEditor: View {
    @EnvironmentObject var store: TrackerStore
    @Environment(\.dismiss) private var dismiss
    @State private var c: Compound
    @State private var halfLifeDays: Double
    @State private var reminderTime: Date
    @State private var confirmDelete = false
    let isNew: Bool

    init(compound: Compound, isNew: Bool) {
        _c = State(initialValue: compound)
        _halfLifeDays = State(initialValue: compound.halfLifeHours / 24)
        _reminderTime = State(initialValue: Calendar.current.date(bySettingHour: compound.schedule.hour,
                                                                  minute: compound.schedule.minute, second: 0, of: .now) ?? .now)
        self.isNew = isNew
    }

    var body: some View {
        NavigationStack {
            Form {
                basics
                schedule
                titration
                if c.kind.isInjectable { injection }
                levels
                Section("Notes") {
                    TextField("Source, batch, anything", text: $c.notes, axis: .vertical)
                }
                if !isNew {
                    Section {
                        Toggle("Active", isOn: $c.isActive)
                        Button("Delete compound and history", role: .destructive) { confirmDelete = true }
                    } footer: {
                        Text("Turn off Active to pause it and keep its history.")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Palette.background)
            .navigationTitle(isNew ? "New compound" : c.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).bold()
                        .disabled(c.name.trimmingCharacters(in: .whitespaces).isEmpty || c.defaultDose <= 0)
                }
            }
            .confirmationDialog("Delete \(c.name)?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    let id = c.id
                    store.update { d in
                        d.compounds.removeAll { $0.id == id }
                        d.doses.removeAll { $0.compoundID == id }
                        d.vials.removeAll { $0.compoundID == id }
                    }
                    dismiss()
                }
            } message: {
                Text("This also removes its logged doses and vials.")
            }
        }
    }

    // MARK: Sections

    private var basics: some View {
        Section("Compound") {
            TextField("Name", text: $c.name)
            Picker("Type", selection: $c.kind) {
                ForEach(CompoundKind.allCases) { Text($0.label).tag($0) }
            }
            .onChange(of: c.kind) { _, k in c.route = k.defaultRoute }
            HStack {
                Text("Dose")
                Spacer()
                TextField("0", value: $c.defaultDose, format: .number)
                    .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(maxWidth: 100)
                Picker("", selection: $c.unit) {
                    ForEach(DoseUnit.allCases) { Text($0.rawValue).tag($0) }
                }
                .labelsHidden().fixedSize()
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(Palette.swatches, id: \.self) { hex in
                        Circle().fill(Color(hex: hex)).frame(width: 28, height: 28)
                            .overlay(Circle().stroke(.white, lineWidth: c.colorHex == hex ? 3 : 0))
                            .onTapGesture { c.colorHex = hex }
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    private var schedule: some View {
        Section {
            Picker("Frequency", selection: $c.schedule.kind) {
                ForEach(ScheduleKind.allCases) { Text($0.label).tag($0) }
            }
            switch c.schedule.kind {
            case .interval:
                HStack {
                    Text("Every")
                    TextField("days", value: $c.schedule.intervalDays, format: .number)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                    Text("days").foregroundStyle(.secondary)
                }
                HStack {
                    ForEach([1.0, 2.0, 3.5, 7.0, 14.0], id: \.self) { d in
                        Button(d == 3.5 ? "3.5" : d.clean) { c.schedule.intervalDays = d }
                            .buttonStyle(.bordered)
                            .tint(c.schedule.intervalDays == d ? Palette.accent : .gray)
                    }
                }
            case .weekdays:
                HStack(spacing: 6) {
                    ForEach(1...7, id: \.self) { wd in
                        let on = c.schedule.weekdays.contains(wd)
                        Button(Calendar.current.veryShortWeekdaySymbols[wd - 1]) {
                            if on { c.schedule.weekdays.removeAll { $0 == wd } } else { c.schedule.weekdays.append(wd) }
                        }
                        .frame(maxWidth: .infinity)
                        .buttonStyle(.bordered)
                        .tint(on ? Palette.accent : .gray)
                    }
                }
            case .daily, .asNeeded:
                EmptyView()
            }
            if c.schedule.kind != .asNeeded {
                DatePicker("Time", selection: $reminderTime, displayedComponents: .hourAndMinute)
                DatePicker("Start date", selection: $c.startDate, displayedComponents: .date)
                Toggle("Reminders", isOn: $c.reminders)
                Stepper("On \(c.schedule.cycleOnWeeks) wk", value: $c.schedule.cycleOnWeeks, in: 0...52)
                Stepper("Off \(c.schedule.cycleOffWeeks) wk", value: $c.schedule.cycleOffWeeks, in: 0...52)
            }
        } header: {
            Text("Schedule")
        } footer: {
            Text(c.schedule.kind == .interval
                 ? "The next dose is counted from the last one you log. Cycling: leave on/off at 0 to run continuously."
                 : "Cycling: leave on/off at 0 to run continuously.")
        }
    }

    private var titration: some View {
        Section {
            ForEach($c.titration) { $step in
                HStack {
                    Stepper("From week \(step.startWeek)", value: $step.startWeek, in: 1...104)
                    TextField("dose", value: $step.dose, format: .number)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 70)
                    Text(c.unit.rawValue).foregroundStyle(.secondary)
                }
            }
            .onDelete { c.titration.remove(atOffsets: $0) }
            Button {
                let nextWeek = (c.titration.map(\.startWeek).max() ?? 0) + 4
                let last = c.titration.sorted { $0.startWeek < $1.startWeek }.last?.dose ?? c.defaultDose
                c.titration.append(TitrationStep(startWeek: max(nextWeek, 1), dose: last))
            } label: {
                Label("Add step", systemImage: "plus")
            }
        } header: {
            Text("Dose steps")
        } footer: {
            Text(c.titration.isEmpty
                 ? "Optional. For step-up dosing, add steps and Apsis switches the dose automatically by week (counted from the start date)."
                 : "This week (week \(c.currentWeek())): \(formatAmount(c.dose(on: .now), c.unit)). Swipe a step to remove it.")
        }
    }

    private var injection: some View {
        Section {
            Picker("Route", selection: $c.route) {
                ForEach(InjectionRoute.allCases) { Text($0.label).tag($0) }
            }
            .onChange(of: c.route) { _, _ in c.siteIDs = [] }
            Picker("Syringe", selection: $c.syringe) {
                ForEach(SyringeSize.allCases) { Text($0.label).tag($0) }
            }
            HStack {
                Text("Concentration (per mL)")
                Spacer()
                TextField("—", value: $c.concentration, format: .number)
                    .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(maxWidth: 90)
                Text("\(c.unit.rawValue)/mL").foregroundStyle(.secondary)
            }
            Toggle("Rotate sites", isOn: $c.rotateSites)
            if c.rotateSites {
                NavigationLink {
                    SitePicker(route: c.route, selection: $c.siteIDs)
                } label: {
                    HStack {
                        Text("Sites in rotation")
                        Spacer()
                        Text(c.siteIDs.isEmpty ? "All \(c.route.short)" : "\(c.siteIDs.count) chosen").foregroundStyle(.secondary)
                    }
                }
            }
        } header: {
            Text("Injection")
        } footer: {
            Text("Concentration is per mL, not the vial size: a 30 mg vial mixed with 2 mL water is 15 mg/mL. Adding the vial on the Vials tab works this out for you and overrides this field.")
        }
    }

    private var levels: some View {
        Section {
            HStack {
                Text("Half-life")
                Spacer()
                TextField("0", value: $halfLifeDays, format: .number)
                    .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(maxWidth: 80)
                Text("days").foregroundStyle(.secondary)
            }
            HStack {
                Text("Time to peak")
                Spacer()
                TextField("0", value: $c.tmaxHours, format: .number)
                    .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(maxWidth: 80)
                Text("hours").foregroundStyle(.secondary)
            }
        } header: {
            Text("Level estimate")
        } footer: {
            Text("Used only to draw the estimated curve on Insights. Leave half-life at 0 to skip it.")
        }
    }

    private func save() {
        c.name = c.name.trimmingCharacters(in: .whitespaces)
        c.halfLifeHours = max(halfLifeDays, 0) * 24
        let comps = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
        c.schedule.hour = comps.hour ?? 8
        c.schedule.minute = comps.minute ?? 0
        if c.schedule.kind == .weekdays && c.schedule.weekdays.isEmpty { c.schedule.weekdays = [2] }
        if c.schedule.intervalDays <= 0 { c.schedule.intervalDays = 7 }
        c.titration.sort { $0.startWeek < $1.startWeek }
        let saved = c
        store.update { d in
            if let i = d.compounds.firstIndex(where: { $0.id == saved.id }) { d.compounds[i] = saved } else { d.compounds.append(saved) }
        }
        dismiss()
    }
}

struct SitePicker: View {
    let route: InjectionRoute
    @Binding var selection: [String]

    var body: some View {
        List {
            Section {
                ForEach(Sites.sites(for: route)) { s in
                    Button {
                        if selection.contains(s.id) { selection.removeAll { $0 == s.id } } else { selection.append(s.id) }
                    } label: {
                        HStack {
                            Text(s.name).foregroundStyle(.primary)
                            Spacer()
                            if selection.contains(s.id) { Image(systemName: "checkmark").foregroundStyle(Palette.accent) }
                        }
                    }
                }
            } footer: {
                Text("Choose none to rotate through every \(route.short) site.")
            }
        }
        .navigationTitle("Sites")
    }
}
