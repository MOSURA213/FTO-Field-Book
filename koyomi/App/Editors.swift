import SwiftUI

struct EntryEditor: View {
    @EnvironmentObject var store: PlannerStore
    @Environment(\.dismiss) private var dismiss
    @State var entry: Entry
    var isNew = true
    @State private var hasTime = true

    init(entry: Entry, isNew: Bool = true) {
        var e = entry
        if isNew && e.time == nil && e.kind != .task {
            let h = Calendar.current.component(.hour, from: .now) + 1
            e.time = Calendar.current.date(bySettingHour: min(h, 22), minute: 0, second: 0, of: e.day)
        }
        if isNew && e.kind == .ma { e.title = "Ma"; e.minutes = 120 }
        _entry = State(initialValue: e)
        self.isNew = isNew
    }

    var body: some View {
        NavigationStack {
            Form {
                if entry.kind != .ma {
                    TextField(entry.kind == .task ? "What needs doing" : "What's happening", text: $entry.title)
                        .font(Face.text(20))
                }
                TextField(entry.kind == .ma ? "What the space is for (optional)" : "Note", text: $entry.note)
                    .font(Face.text(17))
                DatePicker("Day", selection: $entry.day, displayedComponents: .date)
                if entry.kind != .task {
                    DatePicker("Starts", selection: Binding(get: { entry.time ?? entry.day }, set: { entry.time = $0 }),
                               displayedComponents: .hourAndMinute)
                    Stepper("Lasts \(entry.minutes / 60)h \(entry.minutes % 60)m", value: $entry.minutes, in: 15...720, step: 15)
                }
                if entry.kind == .event {
                    Picker("Ink", selection: $entry.ink) {
                        Text("Vermilion").tag("vermilion")
                        Text("Indigo").tag("indigo")
                        Text("Sumi").tag("sumi")
                    }
                    .pickerStyle(.segmented)
                }
                if !isNew {
                    Section {
                        Button("Move to tomorrow") { store.moveToTomorrow(entry); dismiss() }
                        Button("Delete", role: .destructive) { store.delete(entry); dismiss() }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Paper())
            .navigationTitle(entry.kind == .ma ? "間 Ma" : entry.kind == .task ? "To do" : "Event")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        var e = entry
                        e.day = e.day.startOfDay
                        if let t = e.time {
                            let hm = Calendar.current.dateComponents([.hour, .minute], from: t)
                            e.time = Calendar.current.date(bySettingHour: hm.hour ?? 9, minute: hm.minute ?? 0, second: 0, of: e.day)
                        }
                        if isNew { store.add(e) } else { store.save(e) }
                        dismiss()
                    }
                    .bold()
                    .disabled(entry.kind != .ma && entry.title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
