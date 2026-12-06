import SwiftUI

/// Direction A: soft, wonky serif (Fraunces, SOFT 100 / WONK 1) for headlines and numbers,
/// Martian Mono for labels and data. Both are SIL Open Font License fonts bundled with the app.
enum Typeface {
    enum Serif: String {
        case medium = "PinlogSerif-Medium"
        case semibold = "PinlogSerif-SemiBold"
        case italic = "PinlogSerif-Italic"
    }

    static func serif(_ size: CGFloat, _ style: Serif = .medium) -> Font {
        .custom(style.rawValue, size: size)
    }

    static func mono(_ size: CGFloat, bold: Bool = false) -> Font {
        .custom(bold ? "PinlogMono-SemiBold" : "PinlogMono-Regular", size: size)
    }

    static func number(_ n: Int) -> String {
        let words = ["Zero", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine"]
        return n < words.count ? words[n] : "\(n)"
    }
}

/// Uneven corners: one corner tucked in, like the mockup.
struct SoftCard: Shape {
    var radius: CGFloat = 28
    var tucked: CGFloat = 8
    var tuckTop = false

    func path(in rect: CGRect) -> Path {
        UnevenRoundedRectangle(
            topLeadingRadius: tuckTop ? tucked : radius,
            bottomLeadingRadius: tuckTop ? radius : tucked,
            bottomTrailingRadius: radius,
            topTrailingRadius: radius,
            style: .continuous
        ).path(in: rect)
    }
}

/// Mono caption used above numbers and sections.
struct MonoLabel: View {
    let text: String
    var color: Color = Palette.sub
    init(_ text: String, color: Color = Palette.sub) { self.text = text; self.color = color }
    var body: some View { Text(text).font(Typeface.mono(10)).foregroundStyle(color) }
}
