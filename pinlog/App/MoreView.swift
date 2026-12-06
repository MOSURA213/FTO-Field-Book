import SwiftUI
import UserNotifications

struct MoreView: View {
    @EnvironmentObject var store: TrackerStore
    @State private var exportURL: URL?
    @AppStorage(ThemeStore.key, store: ThemeStore.defaults) private var themeRaw = AppTheme.darkroom.rawValue

    var body: some View {
        let s = store.data.settings
        NavigationStack {
            List {
                Section {
                    NavigationLink { HistoryView() } label: { Label("Dose history", systemImage: "list.bullet.rectangle") }
                    NavigationLink { ReconCalculator() } label: { Label("Reconstitution calculator", systemImage: "function") }
                    NavigationLink { SiteHistoryView() } label: { Label("Injection sites", systemImage: "figure.stand") }
                }

                Section {
                    Toggle(isOn: binding(\.remindersEnabled)) { Label("Dose reminders", systemImage: "bell.fill") }
                    Toggle(isOn: binding(\.followUpNudge)) { Label("Nudge 1 hour later if not logged", systemImage: "bell.badge") }
                        .disabled(!s.remindersEnabled)
                    Stepper("Low stock warning at \(s.lowStockDoses) doses", value: binding(\.lowStockDoses), in: 0...20)
                } header: {
                    Text("Reminders")
                } footer: {
                    Text("Reminders show the dose, syringe units and next site, with Log and Skip buttons right on the notification.")
                }

                Section {
                    ForEach(AppTheme.allCases) { th in
                        Button { themeRaw = th.rawValue } label: {
                            HStack(spacing: 12) {
                                HStack(spacing: 3) {
                                    ForEach([th.colors.bg, th.colors.card, th.colors.ink, th.colors.accent], id: \.self) { hex in
                                        Circle().fill(Color(hex: hex)).frame(width: 16, height: 16)
                                            .overlay(Circle().stroke(Color.white.opacity(0.2)))
                                    }
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(th.label).font(Typeface.serif(19, .semibold))
                                    Text(th.blurb).font(Typeface.mono(10)).foregroundStyle(Palette.sub)
                                }
                                Spacer()
                                if themeRaw == th.rawValue { Image(systemName: "checkmark").foregroundStyle(Palette.accent) }
                            }
                        }
                        .foregroundStyle(Palette.cream)
                    }
                } header: {
                    Text("Look")
                }

                Section("Privacy") {
                    Toggle(isOn: binding(\.appLock)) { Label("Lock with Face ID", systemImage: "faceid") }
                    Picker(selection: binding(\.weightUnit)) {
                        Text("lb").tag("lb")
                        Text("kg").tag("kg")
                    } label: { Label("Weight unit", systemImage: "scalemass") }
                }

                Section {
                    if let exportURL {
                        ShareLink(item: exportURL) { Label("Share CSV export", systemImage: "square.and.arrow.up") }
                    }
                    Button { exportURL = Exporter.csv(store.data) } label: {
                        Label(exportURL == nil ? "Export doses, labs and check-ins (CSV)" : "Refresh export", systemImage: "doc.text")
                    }
                } header: {
                    Text("Data")
                } footer: {
                    Text("Everything stays on this phone. There's no account and no server.")
                }

                Section {
                    Text("Apsis is a personal log. Level curves are rough estimates from the numbers you enter, not medical advice or lab values.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Palette.background)
            .navigationTitle("More")
            .onChange(of: s.remindersEnabled) { _, on in
                if on { Task { _ = await Reminders.requestAuthorization() } }
            }
        }
    }

    private func binding<T>(_ key: WritableKeyPath<AppSettings, T>) -> Binding<T> {
        Binding(get: { store.data.settings[keyPath: key] },
                set: { v in store.update { $0.settings[keyPath: key] = v } })
    }
}

struct HistoryView: View {
    @EnvironmentObject var store: TrackerStore
    @State private var filter: UUID?

    private struct DayGroup: Identifiable {
        let day: Date
        let doses: [DoseEntry]
        var id: Date { day }
    }

    var body: some View {
        let data = store.data
        let cal = Calendar.current
        let filtered = data.doses.filter { filter == nil || $0.compoundID == filter }
        let groups = Dictionary(grouping: filtered) { cal.startOfDay(for: $0.date) }
            .map { DayGroup(day: $0.key, doses: $0.value.sorted { $0.date > $1.date }) }
            .sorted { $0.day > $1.day }

        List {
            Section {
                Picker("Compound", selection: $filter) {
                    Text("All").tag(UUID?.none)
                    ForEach(data.compounds) { Text($0.name).tag(Optional($0.id)) }
                }
            }
            if groups.isEmpty { Text("Nothing logged yet.").foregroundStyle(.secondary) }
            ForEach(groups) { g in
                Section(g.day.formatted(.dateTime.weekday(.wide).month().day().year())) {
                    ForEach(g.doses) { d in
                        LoggedRow(entry: d)
                            .swipeActions {
                                Button("Delete", role: .destructive) { store.update { $0.deleteDose(d.id) } }
                            }
                    }
                }
            }
        }
        .navigationTitle("History")
    }
}

struct SiteHistoryView: View {
    @EnvironmentObject var store: TrackerStore
    @State private var selected: String?

    var body: some View {
        let data = store.data
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                BodyMapView(selected: $selected, sites: Sites.all, suggested: nil).card()
                VStack(spacing: 0) {
                    ForEach(Sites.all) { s in
                        let uses = data.doses.filter { $0.siteID == s.id && !$0.isSkipped }
                        HStack {
                            Circle().fill(data.rest(of: s).color).frame(width: 8, height: 8)
                            Text(s.name).font(.subheadline)
                            Text(s.route.short).font(.caption2).foregroundStyle(.secondary)
                            Spacer()
                            Text("\(uses.count)×").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                            Text(data.lastUse(of: s.id).map { $0.formatted(.relative(presentation: .named)) } ?? "never")
                                .font(.caption).frame(minWidth: 90, alignment: .trailing)
                        }
                        .padding(.vertical, 8)
                    }
                }
                .card(padding: 14)
            }
            .padding()
        }
        .background(Palette.background)
        .navigationTitle("Injection sites")
    }
}

enum Exporter {
    static func csv(_ data: TrackerData) -> URL? {
        let iso = ISO8601DateFormatter()
        func esc(_ s: String) -> String { "\"\(s.replacingOccurrences(of: "\"", with: "\"\""))\"" }
        var lines = ["type,date,compound,amount,unit,site,note"]
        for d in data.doses.sorted(by: { $0.date < $1.date }) {
            let c = data.compound(d.compoundID)
            lines.append([d.isSkipped ? "skipped" : "dose", iso.string(from: d.date), esc(c?.name ?? ""), d.amount.clean,
                          c?.unit.rawValue ?? "", esc(Sites.site(d.siteID)?.name ?? ""), esc(d.note ?? "")].joined(separator: ","))
        }
        for l in data.labs.sorted(by: { $0.date < $1.date }) {
            lines.append(["lab", iso.string(from: l.date), esc(l.marker), l.value.clean, esc(l.unit), "", ""].joined(separator: ","))
        }
        for ci in data.checkIns.sorted(by: { $0.date < $1.date }) {
            let note = "energy \(ci.energy ?? 0); mood \(ci.mood ?? 0); libido \(ci.libido ?? 0); sleep \(ci.sleep ?? 0); \(ci.sides.joined(separator: " / ")); \(ci.note)"
            lines.append(["checkin", iso.string(from: ci.date), "", ci.weight?.clean ?? "", data.settings.weightUnit, "", esc(note)].joined(separator: ","))
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Apsis export \(Date.now.formatted(.iso8601.year().month().day())).csv")
        do {
            try lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }
}
