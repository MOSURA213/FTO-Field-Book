import UIKit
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


struct ThemeColors {
    let bg, card, cardHigh, line, ink, sub, accent, warn, bad, healing, track: String
}

enum AppTheme: String, CaseIterable, Identifiable {
    case darkroom, tobacco
    var id: String { rawValue }
    var label: String { self == .darkroom ? "Darkroom" : "Tobacco" }
    var blurb: String { self == .darkroom ? "Warm black, paper grey, safelight red" : "Tobacco brown, tan, amber" }

    var colors: ThemeColors {
        switch self {
        case .darkroom:
            return ThemeColors(bg: "141210", card: "241E1A", cardHigh: "2E2722", line: "3A322C", ink: "E9E2D6",
                               sub: "A89E92", accent: "D2232A", warn: "D9A441", bad: "FF7A45", healing: "8A7F73", track: "D3CABC")
        case .tobacco:
            return ThemeColors(bg: "16120D", card: "2A2118", cardHigh: "362B1F", line: "43372A", ink: "EEE3D0",
                               sub: "B5A68F", accent: "C8743A", warn: "D9A441", bad: "D9573B", healing: "8C7E6A", track: "D9CBB3")
        }
    }
}

/// The chosen theme lives in the shared App Group defaults so the widgets match the app.
enum ThemeStore {
    static let key = "apsis.theme"
    static let defaults = UserDefaults(suiteName: AppGroup.id) ?? .standard

    static var current: AppTheme {
        get { AppTheme(rawValue: defaults.string(forKey: key) ?? "") ?? .darkroom }
        set { defaults.set(newValue.rawValue, forKey: key) }
    }
}

extension UIColor {
    convenience init(hex: String) {
        var v: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&v)
        self.init(red: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                  blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }
}
