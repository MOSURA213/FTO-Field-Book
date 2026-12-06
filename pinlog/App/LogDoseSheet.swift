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
                    if let units, c.syringe.showsUnits {
                        HStack(alignment: .top, spacing: 12) {
                            VStack(spacing: 6) {
                                VerticalJP(text: "吸引量", size: 14)
                                Text("DRAW").font(Typeface.label(8)).tracking(1.4).foregroundStyle(Palette.sub)
                            }
                            .padding(.top, 10)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(units.oneDecimal)
                                    .font(Typeface.display(150))
                                    .foregroundStyle(Palette.second)
                                    .lineLimit(1).minimumScaleFactor(0.4)
                                    .contentTransition(.numericText(value: units))
                                    .animation(.snappy, value: units)
                                Text("UNITS ON A U-100 SYRINGE")
                                    .font(Typeface.label(10)).tracking(1.2)
                            }
                            Spacer(minLength: 0)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        MonoLabel("dose")
                        HStack(alignment: .firstTextBaseline) {
                            TextField("Amount", value: $amount, format: .number)
                                .keyboardType(.decimalPad)
                                .font(Typeface.serif(48, .semibold))
                                .fixedSize()
                            Text(c.unit.rawValue).font(Typeface.serif(22, .italic)).foregroundStyle(Palette.accent)
                            Spacer()
                            Stepper("", value: $amount, in: 0...10000, step: stepSize).labelsHidden()
                        }
                        if let units, c.syringe.showsUnits {
                            HStack {
                                Text("draw \(units.oneDecimal) units").font(Typeface.mono(12, bold: true))
                                Text("· \((units / 100).clean) mL").font(.subheadline).foregroundStyle(.secondary)
                                Spacer()
                                if units > c.syringe.units {
                                    Pill(text: "More than one syringe", color: Palette.warn)
                                }
                            }
                            SyringeView(units: units, capacity: c.syringe.units, color: Typeface.isPrint ? Palette.accent : c.color, track: Typeface.isPrint ? Palette.tint : Color.white.opacity(0.12)).frame(height: 34)
                        } else if c.kind.isInjectable {
                            Text("Add a vial or concentration to see how much to draw.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        if let conc = data.concentration(for: c), c.kind.isInjectable {
                            Text("\(formatAmount(amount, c.unit)) ÷ \(conc.clean) \(c.unit.rawValue)/mL = \((amount / conc).threeDecimal) mL × 100 = \((amount / conc * 100).oneDecimal) units")
                                .font(Typeface.mono(10)).foregroundStyle(Palette.sub)
                        }
                        if let v = data.activeVial(for: c) {
                            Text("From vial \(v.label.isEmpty ? "opened \(v.openedDate.formatted(date: .abbreviated, time: .omitted))" : v.label) · \(formatAmount(v.remainingAmount, c.unit)) left")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .card()

                    VStack(alignment: .leading, spacing: 8) {
                        MonoLabel("when")
                        DatePicker("Time", selection: $date, in: ...Date.now.addingTimeInterval(3600))
                    }
                    .card()

                    if c.kind.isInjectable {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(Typeface.isPrint ? "WHERE TO?" : "Where to?").font(Typeface.serif(30))
                            BodyMapView(selected: $siteID, sites: data.candidateSites(for: c), suggested: data.suggestedSite(for: c)?.id)
                        }
                        .card()
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        MonoLabel("note")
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
                    .sensoryFeedback(.success, trigger: store.data.doses.count)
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

/// Front and back anatomy (muscle shapes from react-body-highlighter) with the
/// injection sites as tappable dots, colored by how rested each one is.
struct BodyMapView: View {
    @EnvironmentObject var store: TrackerStore
    @Binding var selected: String?
    let sites: [InjectionSite]
    let suggested: String?

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                figure(front: true)
                figure(front: false)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 6)
            .background(Palette.cardHigh.opacity(0.6), in: SoftCard(radius: 26, tucked: 8))

            HStack(spacing: 12) {
                legend(Palette.cream, "rested")
                legend(Palette.healing, "healing")
                legend(Palette.bad, "recent")
                legend(Palette.accent, "chosen")
            }
            .font(Typeface.mono(10))
            .foregroundStyle(Palette.sub)

            if let s = Sites.site(selected) {
                let last = store.data.lastUse(of: s.id)
                HStack(alignment: .firstTextBaseline) {
                    Text(s.name).font(Typeface.serif(24, .semibold))
                    Spacer()
                    Text(last.map { "used \($0.formatted(.relative(presentation: .named)))" } ?? "never used")
                        .font(Typeface.mono(10)).foregroundStyle(Palette.sub)
                }
            }
        }
    }

    private func figure(front: Bool) -> some View {
        let candidates = sites.filter { $0.front == front }
        return VStack(spacing: 4) {
            GeometryReader { geo in
                let scale = min(geo.size.width / 100, geo.size.height / 200)
                let dx = (geo.size.width - 100 * scale) / 2
                ZStack(alignment: .topLeading) {
                    ForEach(Array(Anatomy.shapes.enumerated()).filter { $0.element.front == front }, id: \.offset) { item in
                        let shape = item.element
                        let fill = muscleFill(shape, candidates: candidates)
                        Path { p in
                            guard let first = shape.points.first else { return }
                            p.move(to: CGPoint(x: dx + first.x * scale, y: first.y * scale))
                            for pt in shape.points.dropFirst() { p.addLine(to: CGPoint(x: dx + pt.x * scale, y: pt.y * scale)) }
                            p.closeSubpath()
                        }
                        .fill(fill)
                    }
                    ForEach(candidates) { s in
                        let isSel = selected == s.id
                        let size: CGFloat = isSel ? 22 : 15
                        Button { selected = s.id } label: {
                            ZStack {
                                Circle().fill(isSel ? Palette.accent : store.data.rest(of: s).color)
                                Circle().stroke(Palette.background, lineWidth: 2)
                                if s.id == suggested && !isSel {
                                    Circle().stroke(Palette.accent, lineWidth: 2).padding(-4)
                                }
                            }
                            .frame(width: size, height: size)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(s.name)
                        .position(x: dx + s.x * scale, y: s.y * scale)
                    }
                }
            }
            .aspectRatio(0.5, contentMode: .fit)
            MonoLabel(front ? "front" : "back")
        }
        .frame(maxWidth: .infinity)
    }

    private func muscleFill(_ shape: MuscleShape, candidates: [InjectionSite]) -> Color {
        let here = candidates.filter { $0.muscle == shape.muscle && sideOf($0) == shape.side }
        if here.contains(where: { $0.id == selected }) { return Palette.accent.opacity(0.55) }
        if !here.isEmpty { return Palette.cream.opacity(0.22) }
        return Palette.cream.opacity(0.07)
    }

    private func sideOf(_ s: InjectionSite) -> String {
        s.id.hasSuffix("l") ? "l" : "r"
    }

    private func legend(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 4) { Circle().fill(c).frame(width: 9, height: 9); Text(t) }
    }
}
