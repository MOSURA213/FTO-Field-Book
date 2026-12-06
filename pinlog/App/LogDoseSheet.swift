import SwiftUI

struct LogDoseSheet: View {
    @EnvironmentObject var store: TrackerStore
    @Environment(\.dismiss) private var dismiss
    let compound: Compound

    @State private var amount: Double
    @State private var date = Date.now
    @State private var note = ""
    @State private var siteID: String?

    init(compound: Compound) {
        self.compound = compound
        _amount = State(initialValue: compound.dose(on: .now))
    }

    var body: some View {
        let data = store.data
        let c = compound
        let units = data.syringeUnits(for: c, dose: amount)

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("DOSE").font(.caption.bold()).foregroundStyle(.secondary)
                        HStack(alignment: .firstTextBaseline) {
                            TextField("Amount", value: $amount, format: .number)
                                .keyboardType(.decimalPad)
                                .font(.system(size: 40, weight: .bold, design: .rounded))
                                .fixedSize()
                            Text(c.unit.rawValue).font(.title3.weight(.semibold)).foregroundStyle(.secondary)
                            Spacer()
                            Stepper("", value: $amount, in: 0...10000, step: stepSize).labelsHidden()
                        }
                        if let units, c.syringe.showsUnits {
                            HStack {
                                Text("Draw \(units.clean) units").font(.subheadline.bold())
                                Text("· \((units / 100).clean) mL").font(.subheadline).foregroundStyle(.secondary)
                                Spacer()
                                if units > c.syringe.units {
                                    Pill(text: "More than one syringe", color: Palette.warn)
                                }
                            }
                            SyringeView(units: units, capacity: c.syringe.units, color: c.color).frame(height: 34)
                        } else if c.kind.isInjectable {
                            Text("Add a vial or concentration to see how much to draw.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        if let v = data.activeVial(for: c) {
                            Text("From vial \(v.label.isEmpty ? "opened \(v.openedDate.formatted(date: .abbreviated, time: .omitted))" : v.label) · \(formatAmount(v.remainingAmount, c.unit)) left")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .card()

                    VStack(alignment: .leading, spacing: 8) {
                        Text("WHEN").font(.caption.bold()).foregroundStyle(.secondary)
                        DatePicker("Time", selection: $date, in: ...Date.now.addingTimeInterval(3600))
                    }
                    .card()

                    if c.kind.isInjectable {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("SITE").font(.caption.bold()).foregroundStyle(.secondary)
                                Spacer()
                                if let s = Sites.site(siteID) { Text(s.name).font(.subheadline.bold()) }
                            }
                            BodyMapView(selected: $siteID, sites: data.candidateSites(for: c), suggested: data.suggestedSite(for: c)?.id)
                        }
                        .card()
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("NOTE").font(.caption.bold()).foregroundStyle(.secondary)
                        TextField("PIP, batch, how you feel…", text: $note, axis: .vertical)
                    }
                    .card()
                }
                .padding()
            }
            .background(Palette.background)
            .navigationTitle(c.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Log") {
                        store.update {
                            $0.log(compoundID: c.id, amount: amount, date: date, note: note.isEmpty ? nil : note,
                                   siteID: siteID, useSuggestedSite: false)
                        }
                        dismiss()
                    }
                    .bold()
                    .disabled(amount <= 0)
                }
            }
            .onAppear {
                if siteID == nil, c.kind.isInjectable, c.rotateSites { siteID = data.suggestedSite(for: c)?.id }
            }
        }
    }

    private var stepSize: Double {
        switch compound.unit {
        case .mcg: return 50
        case .iu: return 0.5
        case .ml: return 0.05
        case .mg: return compound.defaultDose >= 20 ? 10 : 0.25
        }
    }
}

/// Front/back body outline with tappable injection sites colored by how rested they are.
struct BodyMapView: View {
    @EnvironmentObject var store: TrackerStore
    @Binding var selected: String?
    let sites: [InjectionSite]
    let suggested: String?
    @State private var front = true

    var body: some View {
        VStack(spacing: 10) {
            Picker("", selection: $front) {
                Text("Front").tag(true)
                Text("Back").tag(false)
            }
            .pickerStyle(.segmented)

            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                ZStack {
                    BodySilhouette().fill(Color.white.opacity(0.07))
                    BodySilhouette().stroke(Color.white.opacity(0.2), lineWidth: 1)
                    ForEach(sites.filter { $0.front == front }) { s in
                        let rest = store.data.rest(of: s)
                        let isSel = selected == s.id
                        Button { selected = s.id } label: {
                            ZStack {
                                Circle().fill(rest.color.opacity(isSel ? 1 : 0.75)).frame(width: isSel ? 26 : 20, height: isSel ? 26 : 20)
                                if isSel { Circle().stroke(.white, lineWidth: 2.5).frame(width: 30, height: 30) }
                                if s.id == suggested && !isSel {
                                    Circle().stroke(Palette.accent, style: StrokeStyle(lineWidth: 2, dash: [3, 2])).frame(width: 28, height: 28)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .position(x: s.x * w, y: s.y * h)
                    }
                }
            }
            .aspectRatio(0.55, contentMode: .fit)
            .frame(maxHeight: 380)
            .frame(maxWidth: .infinity)

            HStack(spacing: 14) {
                legend(SiteRest.fresh)
                legend(SiteRest.resting)
                legend(SiteRest.sore)
                HStack(spacing: 4) {
                    Circle().stroke(Palette.accent, style: StrokeStyle(lineWidth: 1.5, dash: [2, 2])).frame(width: 10, height: 10)
                    Text("Suggested")
                }
            }
            .font(.caption2).foregroundStyle(.secondary)

            if let s = Sites.site(selected) {
                let last = store.data.lastUse(of: s.id)
                Text(last.map { "\(s.name) last used \($0.formatted(.relative(presentation: .named)))" } ?? "\(s.name) hasn't been used yet")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .onAppear {
            if let s = Sites.site(selected ?? suggested) { front = s.front }
        }
    }

    private func legend(_ r: SiteRest) -> some View {
        HStack(spacing: 4) {
            Circle().fill(r.color).frame(width: 8, height: 8)
            Text(r.label)
        }
    }
}

/// Simple, stylized human outline drawn in a unit box.
struct BodySilhouette: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        func r(_ x: Double, _ y: Double, _ rw: Double, _ rh: Double, _ corner: Double) -> Path {
            Path(roundedRect: CGRect(x: rect.minX + x * w, y: rect.minY + y * h, width: rw * w, height: rh * h),
                 cornerRadius: corner * w)
        }
        var p = Path()
        // Head and neck
        p.addEllipse(in: CGRect(x: rect.minX + 0.43 * w, y: rect.minY + 0.02 * h, width: 0.14 * w, height: 0.11 * h))
        p.addPath(r(0.47, 0.12, 0.06, 0.04, 0.02))
        // Torso
        p.addPath(r(0.34, 0.16, 0.32, 0.33, 0.1))
        // Hips
        p.addPath(r(0.33, 0.43, 0.34, 0.12, 0.08))
        // Arms
        p.addPath(r(0.22, 0.18, 0.11, 0.32, 0.05))
        p.addPath(r(0.67, 0.18, 0.11, 0.32, 0.05))
        p.addPath(r(0.19, 0.48, 0.09, 0.14, 0.04))
        p.addPath(r(0.72, 0.48, 0.09, 0.14, 0.04))
        // Legs
        p.addPath(r(0.34, 0.53, 0.145, 0.42, 0.06))
        p.addPath(r(0.515, 0.53, 0.145, 0.42, 0.06))
        return p
    }
}
