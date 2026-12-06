import SwiftUI

/// Inks: off-white paper, indigo, vermilion and a softened, grey sumi.
enum Ink {
    static let paper = Color(red: 241/255, green: 236/255, blue: 225/255)
    static let indigo = Color(red: 38/255, green: 60/255, blue: 104/255)
    static let vermilion = Color(red: 216/255, green: 68/255, blue: 44/255)
    static let sumi = Color(red: 70/255, green: 68/255, blue: 66/255)
    static let mute = Color(red: 138/255, green: 132/255, blue: 123/255)
    static let tint = Color(red: 226/255, green: 219/255, blue: 205/255)

    static func named(_ name: String) -> Color {
        switch name {
        case "indigo": return indigo
        case "vermilion": return vermilion
        case "tint": return tint
        default: return sumi
        }
    }
}

/// Type, all from the Taylor Penton collection, plus a Japanese face for kanji.
/// If a font file is missing the system substitutes its own, so the app still runs.
enum Face {
    /// TayKari: condensed black. Dates, times, headlines, tabs.
    static func head(_ size: CGFloat) -> Font { .custom("TayKariRegular", size: size) }
    /// Birdie: wide caps. Small labels; use uppercase and tracking.
    static func label(_ size: CGFloat) -> Font { .custom("TAYBirdieRegular", size: size) }
    /// Bea: soft upper and lowercase. Anything you read.
    static func text(_ size: CGFloat) -> Font { .custom("TAYBeaRegular", size: size) }
    /// Dreamboat: extended. The wordmark.
    static func wide(_ size: CGFloat) -> Font { .custom("TAYDreamboatRegular", size: size) }
    /// Milkbar: round and chunky. Habit numbers.
    static func round(_ size: CGFloat) -> Font { .custom("TAYMilkbarRegular", size: size) }
    static func jp(_ size: CGFloat, black: Bool = true) -> Font { .custom(black ? "KoyomiJP-Black" : "KoyomiJP-Regular", size: size) }
}

/// Paper ground: a tiled washi texture.
struct Paper: View {
    var body: some View {
        Image("paper").resizable(resizingMode: .tile).ignoresSafeArea()
    }
}

/// Makes ink look hand-printed: uneven coverage and small voids, from a tiled mask.
struct Printed: ViewModifier {
    func body(content: Content) -> some View {
        content.mask {
            Image("inkmask").resizable(resizingMode: .tile)
        }
    }
}

extension View {
    func printed() -> some View { modifier(Printed()) }
}

/// A small tracked uppercase label.
struct Caps: View {
    let text: String
    var color: Color = Ink.mute
    init(_ text: String, color: Color = Ink.mute) { self.text = text; self.color = color }
    var body: some View {
        Text(text.uppercased()).font(Face.label(11)).tracking(2).foregroundStyle(color)
    }
}

/// Kanji set top to bottom.
struct VerticalKanji: View {
    let text: String
    var size: CGFloat = 15
    var color: Color = Ink.vermilion
    var body: some View {
        VStack(spacing: size * 0.08) {
            ForEach(Array(text.enumerated()), id: \.offset) { _, ch in
                Text(String(ch)).font(Face.jp(size))
            }
        }
        .foregroundStyle(color)
        .accessibilityHidden(true)
    }
}

/// A solid block of ink with rounded corners.
struct InkBlock<Content: View>: View {
    var color: Color = Ink.indigo
    var radius: CGFloat = 6
    @ViewBuilder var content: Content
    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background {
                RoundedRectangle(cornerRadius: radius).fill(color).printed()
            }
    }
}
