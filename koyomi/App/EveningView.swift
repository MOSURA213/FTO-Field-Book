import SwiftUI

/// The evening ritual: ichigo ichie (one moment worth keeping) and kaizen (1% better tomorrow).
struct EveningView: View {
    @EnvironmentObject var store: PlannerStore
    @Environment(\.dismiss) private var dismiss
    let day: Date
    @State private var moment = ""
    @State private var kaizen = ""

    var body: some View {
        let entries = store.entries(on: day)
        let done = entries.filter { $0.done }.count
        let letGo = entries.filter { $0.letGo }.count
        let moved = store.log(day).moved

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("EVENING").font(Face.head(66)).foregroundStyle(Ink.sumi)
                        Caps("Two questions, then sleep")
                    }
                    Spacer()
                    VerticalKanji(text: "夜", size: 20)
                }
                .padding(.top, 18)

                InkBlock(color: Ink.vermilion) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("一期一会").font(Face.jp(16))
                        Text("ICHIGO ICHIE").font(Face.label(10)).tracking(2)
                        Text("This day happens once. What was worth keeping?").font(Face.text(17))
                        TextField("One moment…", text: $moment, axis: .vertical)
                            .font(Face.text(18)).foregroundStyle(Ink.sumi)
                            .lineLimit(2...5)
                            .padding(12)
                            .background(Ink.paper, in: RoundedRectangle(cornerRadius: 4))
                    }
                    .foregroundStyle(Ink.paper)
                }

                InkBlock(color: Ink.indigo) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("改善").font(Face.jp(16))
                        Text("KAIZEN").font(Face.label(10)).tracking(2)
                        Text("One thing to do 1% better tomorrow. You'll see it in the morning.").font(Face.text(17))
                        TextField("Write it here…", text: $kaizen, axis: .vertical)
                            .font(Face.text(18)).foregroundStyle(Ink.sumi)
                            .lineLimit(1...3)
                            .padding(12)
                            .background(Ink.paper, in: RoundedRectangle(cornerRadius: 4))
                    }
                    .foregroundStyle(Ink.paper)
                }

                Caps("Today")
                HStack(alignment: .top) {
                    stat("\(done)", "DONE", Ink.sumi)
                    stat("\(letGo)", "LET GO", Ink.vermilion)
                    stat("\(moved)", "MOVED", Ink.indigo)
                }

                Button {
                    store.setLog(day) { $0.moment = moment; $0.kaizen = kaizen }
                    dismiss()
                } label: {
                    HStack { Spacer(); Text("GOOD NIGHT").font(Face.label(15)).tracking(2.6); Spacer() }
                        .foregroundStyle(Ink.paper).frame(minHeight: 54)
                        .background { Capsule().fill(Ink.sumi).printed() }
                }
                .buttonStyle(.plain)
                .sensoryFeedback(.success, trigger: store.log(day).kaizen)

                let past = store.data.logs.filter { !$0.value.moment.isEmpty && $0.key < day.dayKey }.sorted { $0.key > $1.key }.prefix(5)
                if !past.isEmpty {
                    Caps("Moments kept")
                    ForEach(Array(past), id: \.key) { item in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.key).font(Face.label(9)).tracking(1.2).foregroundStyle(Ink.mute)
                            Text(item.value.moment).font(Face.text(17)).foregroundStyle(Ink.sumi)
                        }
                    }
                }
            }
            .padding(22)
        }
        .background(Paper())
        .onAppear {
            let l = store.log(day)
            moment = l.moment
            kaizen = l.kaizen
        }
    }

    private func stat(_ v: String, _ label: String, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(v).font(Face.head(46)).foregroundStyle(c)
            Text(label).font(Face.label(10)).tracking(1.4).foregroundStyle(Ink.mute)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct SeasonView: View {
    var body: some View {
        let ko = Seasons.current()
        let next = Seasons.next(after: ko)
        let left = Seasons.daysLeft()
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top) {
                    Spacer()
                    ZStack {
                        Circle().fill(Ink.vermilion).printed()
                        Text(String(ko.kanji.prefix(1))).font(Face.jp(96)).foregroundStyle(Ink.paper)
                    }
                    .frame(width: 210, height: 210)
                    Spacer()
                    VerticalKanji(text: ko.kanji, size: 22, color: Ink.indigo)
                }
                .padding(.top, 24)

                Text("KŌ \(ko.id)   FROM \(ko.startLabel)   \(ko.sekki.english.uppercased())")
                    .font(Face.label(10)).tracking(1.4).foregroundStyle(Ink.mute)
                Text(ko.english.uppercased() + ".").font(Face.head(40)).foregroundStyle(Ink.sumi)
                    .fixedSize(horizontal: false, vertical: true)
                Text(ko.romaji).font(Face.text(18)).foregroundStyle(Ink.mute)
                Text("Part of \(ko.sekki.kanji) \(ko.sekki.romaji), \(ko.sekki.english.lowercased()). \(left == 1 ? "Last day of this season." : "\(left) days left.")")
                    .font(Face.text(18)).foregroundStyle(Ink.sumi)

                Caps("Next")
                InkBlock(color: Ink.indigo) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(next.kanji).font(Face.jp(18))
                        Text("\(next.english)   \(next.startLabel)").font(Face.text(16))
                    }
                    .foregroundStyle(Ink.paper)
                }

                Caps("The year in 72")
                GeometryReader { g in
                    HStack(spacing: 1.2) {
                        ForEach(Seasons.ko.sorted { $0.ordinal < $1.ordinal }) { k in
                            Rectangle()
                                .fill(k.id == ko.id ? Ink.vermilion : k.ordinal < ko.ordinal ? Ink.sumi : Ink.tint)
                        }
                    }
                    .frame(width: g.size.width)
                }
                .frame(height: 28)
                .printed()
                HStack { Caps("Jan"); Spacer(); Caps("Dec") }
            }
            .padding(22)
        }
        .background(Paper())
        .presentationDragIndicator(.visible)
    }
}
