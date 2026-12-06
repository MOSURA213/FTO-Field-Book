import SwiftUI

struct HabitsView: View {
    @EnvironmentObject var store: PlannerStore
    @State private var naming = false
    @State private var draft = ""

    var body: some View {
        let today = Date.now.startOfDay
        let week = (0..<7).map { today.adding(days: $0 - 6) }
        let ko = Seasons.current(today)
        let seasonStart = Seasons.startDate(of: Seasons.ko[(ko.id - 1) / 3 * 3], near: today.adding(days: -16))
        let habits = store.data.habits
        let total = habits.reduce(0) { sum, h in sum + h.days.filter { k in k >= seasonStart.dayKey && k <= today.dayKey }.count }
        let possible = max(1, habits.count * max(1, (Calendar.current.dateComponents([.day], from: seasonStart, to: today).day ?? 0) + 1))
        let pct = Int(Double(total) / Double(possible) * 100)

        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Masthead(right: ko.sekki.english.uppercased())

                InkBlock(color: Ink.indigo) {
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                Text("侘寂").font(Face.jp(12))
                                Text("WABI-SABI").font(Face.label(9)).tracking(1.6)
                            }
                            Text("\(total) DAYS").font(Face.round(40))
                            Text("kept this season, \(ko.sekki.english.lowercased())").font(Face.text(15))
                            Text("A missed day leaves a gap, never a reset.").font(Face.text(13)).opacity(0.85)
                        }
                        Spacer()
                        ZStack {
                            Circle().fill(Ink.vermilion).printed()
                            Text("\(min(pct, 100))%").font(Face.round(24))
                        }
                        .frame(width: 84, height: 84)
                    }
                    .foregroundStyle(Ink.paper)
                }

                HStack {
                    Caps("Habits")
                    Spacer()
                    HStack(spacing: 0) {
                        ForEach(week, id: \.self) { d in
                            let wd = Calendar.current.component(.weekday, from: d)
                            Text(Seasons.weekdayKanji[wd - 1]).font(Face.jp(11))
                                .foregroundStyle(wd == 1 ? Ink.vermilion : wd == 7 ? Ink.indigo : Ink.mute)
                                .frame(width: 26)
                        }
                    }
                }

                ForEach(habits) { h in
                    HabitRow(habit: h, week: week)
                        .contextMenu {
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                store.update { $0.habits.removeAll { $0.id == h.id } }
                            }
                        }
                }

                AddButton(title: "+ HABIT") { draft = ""; naming = true }

                Text("SHU HA RI: LEARN THE FORM, BEND IT, LEAVE IT.")
                    .font(Face.label(9)).tracking(1.2).foregroundStyle(Ink.mute)
                    .padding(.top, 8)
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .alert("New habit", isPresented: $naming) {
            TextField("Walk, read, stretch…", text: $draft)
            Button("Add") {
                let name = draft.trimmingCharacters(in: .whitespaces)
                guard !name.isEmpty else { return }
                let inks = ["vermilion", "indigo", "sumi"]
                store.update { $0.habits.append(Habit(name: name, ink: inks[$0.habits.count % 3])) }
            }
            Button("Cancel", role: .cancel) {}
        }
    }
}

struct HabitRow: View {
    @EnvironmentObject var store: PlannerStore
    let habit: Habit
    let week: [Date]

    var body: some View {
        let color = Ink.named(habit.ink)
        let stage = habit.stage
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 6) {
                Text(habit.name).font(Face.text(19)).foregroundStyle(Ink.sumi).lineLimit(1)
                HStack(spacing: 8) {
                    Text(stage.kanji).font(Face.jp(12)).foregroundStyle(Ink.paper)
                        .frame(width: 22, height: 22)
                        .background { Circle().fill(color).printed() }
                    Text("\(stage.romaji)  \(stage.meaning)  ·  \(habit.days.count)").font(Face.label(9)).tracking(1).foregroundStyle(Ink.mute)
                }
            }
            Spacer()
            HStack(spacing: 0) {
                ForEach(week, id: \.self) { d in
                    let on = habit.days.contains(d.dayKey)
                    Button { store.toggleHabit(habit, on: d) } label: {
                        ZStack {
                            if on { Circle().fill(color).printed() }
                            else { Circle().stroke(color.opacity(0.55), lineWidth: 1.4) }
                        }
                        .frame(width: 19, height: 19)
                        .frame(width: 26, height: 30)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .sensoryFeedback(.selection, trigger: on)
                }
            }
        }
    }
}
