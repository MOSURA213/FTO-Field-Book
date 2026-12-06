import SwiftUI

struct HistoryView: View {
    @EnvironmentObject var store: TrackerStore

    private struct DayGroup: Identifiable {
        let day: Date
        let doses: [DoseEntry]
        var id: Date { day }
    }

    private var grouped: [DayGroup] {
        let cal = Calendar.current
        let dict = Dictionary(grouping: store.data.doses) { cal.startOfDay(for: $0.date) }
        return dict.keys.sorted(by: >).map { day in
            DayGroup(day: day, doses: (dict[day] ?? []).sorted { $0.date > $1.date })
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if store.data.doses.isEmpty {
                    Text("Nothing logged yet.").foregroundStyle(.secondary)
                }
                ForEach(grouped) { group in
                    Section(group.day.formatted(.dateTime.weekday(.wide).month().day())) {
                        ForEach(group.doses) { d in
                            row(d)
                                .swipeActions {
                                    Button("Delete", role: .destructive) {
                                        store.update { data in data.doses.removeAll { $0.id == d.id } }
                                    }
                                }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Palette.background)
            .navigationTitle("History")
        }
    }

    @ViewBuilder private func row(_ d: DoseEntry) -> some View {
        let c = store.data.compound(d.compoundID)
        HStack {
            Circle().fill(c?.color ?? .gray).frame(width: 8, height: 8)
            VStack(alignment: .leading) {
                Text(c?.name ?? "Deleted compound")
                if let note = d.note {
                    Text(note).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            VStack(alignment: .trailing) {
                Text(formatAmount(d.amount, c?.unit ?? .mg)).monospacedDigit()
                Text(d.date.formatted(date: .omitted, time: .shortened)).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
