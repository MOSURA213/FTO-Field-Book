import SwiftUI

struct NotesView: View {
    @EnvironmentObject var store: PlannerStore
    @State private var writing: Note?

    var body: some View {
        let notes = store.data.notes.sorted { $0.date > $1.date }
        let todayCount = notes.filter { Calendar.current.isDateInToday($0.date) }.count
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Masthead(right: Date.now.formatted(.dateTime.weekday(.abbreviated).month(.twoDigits).day(.twoDigits)).uppercased())
                HStack(alignment: .top) {
                    Text("NOTES").font(Face.head(72)).foregroundStyle(Ink.sumi)
                    Spacer()
                    VerticalKanji(text: "覚え書き", size: 15)
                }
                Caps("\(todayCount) today   \(notes.count) in all")
                Button {
                    writing = Note(tag: "IDEA", body: "")
                } label: {
                    HStack { Spacer(); Text("+ NEW NOTE").font(Face.label(15)).tracking(2.4); Spacer() }
                        .foregroundStyle(Ink.paper).frame(minHeight: 52)
                        .background { Capsule().fill(Ink.sumi).printed() }
                }
                .buttonStyle(.plain)
                ForEach(notes) { n in
                    let bg = Ink.named(n.ink)
                    let fg = n.ink == "tint" ? Ink.sumi : Ink.paper
                    InkBlock(color: bg) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text(n.tag.uppercased()).font(Face.label(10)).tracking(2)
                                Spacer()
                                Text(n.date.formatted(.dateTime.month(.abbreviated).day().hour().minute()).uppercased())
                                    .font(Face.label(10)).tracking(1)
                            }
                            Text(n.body).font(Face.text(19)).fixedSize(horizontal: false, vertical: true)
                        }
                        .foregroundStyle(fg)
                    }
                    .onTapGesture { writing = n }
                    .contextMenu {
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            store.update { $0.notes.removeAll { $0.id == n.id } }
                        }
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .sheet(item: $writing) { n in NoteEditor(note: n) }
    }
}

struct NoteEditor: View {
    @EnvironmentObject var store: PlannerStore
    @Environment(\.dismiss) private var dismiss
    @State var note: Note
    private let tags = [("IDEA", "vermilion"), ("THOUGHT", "indigo"), ("LIST", "tint"), ("PLAN", "sumi")]

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 8) {
                    ForEach(tags, id: \.0) { t in
                        Button {
                            note.tag = t.0; note.ink = t.1
                        } label: {
                            Text(t.0).font(Face.label(11)).tracking(1.4)
                                .foregroundStyle(t.1 == "tint" ? Ink.sumi : Ink.paper)
                                .padding(.horizontal, 12).padding(.vertical, 8)
                                .background { Capsule().fill(Ink.named(t.1)).printed() }
                                .opacity(note.tag == t.0 ? 1 : 0.45)
                        }
                        .buttonStyle(.plain)
                    }
                }
                TextField("Write it down…", text: $note.body, axis: .vertical)
                    .font(Face.text(21))
                    .lineLimit(4...20)
                Spacer()
            }
            .padding(22)
            .background(Paper())
            .navigationTitle("覚え書き")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.update { d in
                            if let i = d.notes.firstIndex(where: { $0.id == note.id }) { d.notes[i] = note } else { d.notes.append(note) }
                        }
                        dismiss()
                    }
                    .bold()
                    .disabled(note.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
