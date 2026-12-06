import SwiftUI

/// A horizontal insulin syringe showing how far to draw.
struct SyringeView: View {
    let units: Double
    let capacity: Double
    let color: Color
    var showTicks: Bool = true

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let barrelW = w * 0.78
            let fill = min(max(units / max(capacity, 1), 0), 1)
            ZStack(alignment: .leading) {
                // Plunger rod
                Rectangle()
                    .fill(Color.white.opacity(0.25))
                    .frame(width: w * 0.12, height: h * 0.18)
                    .offset(x: w * 0.0)
                // Barrel
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: h * 0.18)
                        .fill(Color.white.opacity(0.06))
                    RoundedRectangle(cornerRadius: h * 0.18)
                        .fill(color.opacity(0.85))
                        .frame(width: barrelW * fill)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    if showTicks {
                        HStack(spacing: 0) {
                            ForEach(0..<11) { i in
                                Rectangle()
                                    .fill(Color.white.opacity(i % 5 == 0 ? 0.5 : 0.25))
                                    .frame(width: 1, height: h * (i % 5 == 0 ? 0.55 : 0.32))
                                if i < 10 { Spacer(minLength: 0) }
                            }
                        }
                        .padding(.horizontal, 2)
                    }
                    RoundedRectangle(cornerRadius: h * 0.18)
                        .stroke(Color.white.opacity(0.35), lineWidth: 1)
                }
                .frame(width: barrelW, height: h * 0.7)
                .offset(x: w * 0.12)
                // Needle hub and needle
                Rectangle()
                    .fill(Color.white.opacity(0.4))
                    .frame(width: w * 0.04, height: h * 0.32)
                    .offset(x: w * 0.9)
                Rectangle()
                    .fill(Color.white.opacity(0.6))
                    .frame(width: w * 0.06, height: 1.5)
                    .offset(x: w * 0.94)
            }
            .frame(height: h)
        }
    }
}

struct CardBackground: ViewModifier {
    var padding: CGFloat = 16
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Palette.stroke))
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
        .font(.caption2.weight(.semibold))
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .foregroundStyle(color)
        .background(color.opacity(0.14), in: Capsule())
    }
}
