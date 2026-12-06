import SwiftUI

/// How far to draw, as a soft bar filling from the needle end.
struct SyringeView: View {
    let units: Double
    let capacity: Double
    let color: Color
    var showTicks: Bool = true
    var track: Color = Color.white.opacity(0.12)

    var body: some View {
        GeometryReader { geo in
            let fill = min(max(units / max(capacity, 1), 0), 1)
            let shape = Typeface.isPrint ? AnyShape(RoundedRectangle(cornerRadius: 2)) : AnyShape(Capsule())
            ZStack(alignment: .trailing) {
                shape.fill(track)
                shape.fill(color).frame(width: max(geo.size.height, geo.size.width * fill))
                    .animation(.snappy, value: fill)
                if showTicks {
                    HStack(spacing: 0) {
                        ForEach(0..<9) { i in
                            Spacer(minLength: 0)
                            Rectangle().fill(Color.black.opacity(0.12)).frame(width: 1, height: geo.size.height * 0.45)
                        }
                        Spacer(minLength: 0)
                    }
                }
            }
        }
    }
}

struct CardBackground: ViewModifier {
    var padding: CGFloat = 16
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(Palette.card, in: SoftCard())
    }
}

extension View {
    func card(padding: CGFloat = 16) -> some View { modifier(CardBackground(padding: padding)) }
}

struct Pill: View {
    let text: String
    var color: Color = .white.opacity(0.7)
    var systemImage: String? = nil

    var body: some View {
        HStack(spacing: 4) {
            if let systemImage { Image(systemName: systemImage) }
            Text(text)
        }
        .font(Typeface.mono(10))
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .foregroundStyle(color)
        .background(color.opacity(0.14), in: Capsule())
    }
}
