import UIKit
import SwiftUI

/// Type. Print themes (Sumi, Washi) use a condensed heavy grotesque for headlines and numbers
/// (placeholder: Anybody, OFL; swap the files for Magmatic once licensed), a wide tracked
/// grotesque for labels, and a Japanese face for small kanji accents.
/// The older themes keep Fraunces + Martian Mono.
enum Typeface {
    enum Serif: String {
        case medium = "PinlogSerif-Medium"
        case semibold = "PinlogSerif-SemiBold"
        case italic = "PinlogSerif-Italic"
    }

    static var isPrint: Bool { ThemeStore.current.isPrint }
    /// The Nagori look: Taylor Penton type (TayKari, Birdie, Bea) on paper.
    static var isNagori: Bool { ThemeStore.current == .nagori }

    static func serif(_ size: CGFloat, _ style: Serif = .medium) -> Font {
        if isNagori { return size >= 22 ? .custom("TayKariRegular", size: size * 1.08) : .custom("TAYBeaRegular", size: size * 1.1) }
        if isPrint { return display(size, heavy: size >= 22 || style == .semibold) }
        return .custom(style.rawValue, size: size)
    }

    static func mono(_ size: CGFloat, bold: Bool = false) -> Font {
        if isPrint { return label(size, bold: bold) }
        return .custom(bold ? "PinlogMono-SemiBold" : "PinlogMono-Regular", size: size)
    }

    /// Condensed heavy display face for headlines and big numbers.
    static func display(_ size: CGFloat, heavy: Bool = true) -> Font {
        if isNagori { return .custom("TayKariRegular", size: size * 1.08) }
        return .custom(heavy ? "ApsisDisplay-Heavy" : "ApsisDisplay-Bold", size: size)
    }

    /// Wide label face; use uppercase text with tracking.
    static func label(_ size: CGFloat, bold: Bool = true) -> Font {
        if isNagori { return .custom("TAYBirdieRegular", size: size * 1.12) }
        return .custom(bold ? "ApsisLabel-Bold" : "ApsisLabel-Medium", size: size)
    }

    /// Readable sentence text: Bea in the Nagori look, the system face otherwise.
    static func text(_ size: CGFloat) -> Font {
        isNagori ? .custom("TAYBeaRegular", size: size * 1.1) : .system(size: size)
    }

    /// Japanese accent face (subset; only the kanji used in the app are included).
    static func jp(_ size: CGFloat, black: Bool = true) -> Font {
        .custom(black ? "ApsisJP-Black" : "ApsisJP-Regular", size: size)
    }

    static func number(_ n: Int) -> String {
        let words = ["Zero", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine"]
        return n < words.count ? words[n] : "\(n)"
    }
}

/// Card shape. Print themes use a near-square block; older themes keep the soft tucked corner.
struct SoftCard: Shape {
    var radius: CGFloat = 28
    var tucked: CGFloat = 8
    var tuckTop = false

    func path(in rect: CGRect) -> Path {
        if Typeface.isPrint { return RoundedRectangle(cornerRadius: 3).path(in: rect) }
        return UnevenRoundedRectangle(
            topLeadingRadius: tuckTop ? tucked : radius,
            bottomLeadingRadius: tuckTop ? radius : tucked,
            bottomTrailingRadius: radius,
            topTrailingRadius: radius,
            style: .continuous
        ).path(in: rect)
    }
}

/// Small caption above numbers and sections. Uppercase and tracked in print themes.
struct MonoLabel: View {
    let text: String
    var color: Color = Palette.sub
    init(_ text: String, color: Color = Palette.sub) { self.text = text; self.color = color }
    var body: some View {
        if Typeface.isPrint {
            Text(text.uppercased()).font(Typeface.label(9)).tracking(1.4).foregroundStyle(color)
        } else {
            Text(text).font(Typeface.mono(10)).foregroundStyle(color)
        }
    }
}

/// Kanji set top-to-bottom, like a column of Japanese print.
struct VerticalJP: View {
    let text: String
    var size: CGFloat = 14
    var color: Color = Palette.accent
    var body: some View {
        VStack(spacing: size * 0.06) {
            ForEach(Array(text.enumerated()), id: \.offset) { _, ch in
                Text(String(ch)).font(Typeface.jp(size))
            }
        }
        .foregroundStyle(color)
        .accessibilityHidden(true)
    }
}

/// A solid number disc with the figure knocked out.
struct CircledNumber: View {
    let n: Int
    var color: Color = Palette.cream
    var body: some View {
        Text("\(n)").font(Typeface.display(14)).foregroundStyle(Palette.background)
            .frame(width: 22, height: 22).background(color, in: Circle())
    }
}

struct ThemeColors {
    let bg, card, cardHigh, line, ink, sub, accent, second, tint, warn, bad, healing, track: String
}

enum AppTheme: String, CaseIterable, Identifiable {
    case nagori, sumi, washi, darkroom, tobacco
    var id: String { rawValue }
    var label: String {
        switch self {
        case .nagori: return "Nagori"
        case .sumi: return "Sumi"
        case .washi: return "Washi"
        case .darkroom: return "Darkroom"
        case .tobacco: return "Tobacco"
        }
    }
    var blurb: String {
        switch self {
        case .nagori: return "Paper, grey sumi, vermilion and indigo, like Nagori"
        case .sumi: return "Printed on black: cream, vermilion, indigo"
        case .washi: return "Printed on warm white: sumi, vermilion, indigo"
        case .darkroom: return "Warm black, paper grey, safelight red"
        case .tobacco: return "Tobacco brown, tan, amber"
        }
    }
    var isPrint: Bool { self == .nagori || self == .sumi || self == .washi }
    var isLight: Bool { self == .washi || self == .nagori }

    var colors: ThemeColors {
        switch self {
        case .nagori:
            return ThemeColors(bg: "F1ECE1", card: "E8E1D3", cardHigh: "8A847B", line: "F1ECE1", ink: "464442",
                               sub: "8A847B", accent: "D8442C", second: "263C68", tint: "E2DBCD",
                               warn: "B87A12", bad: "D8442C", healing: "CFC7B8", track: "E2DBCD")
        case .sumi:
            return ThemeColors(bg: "151413", card: "1E1D1B", cardHigh: "8E887F", line: "151413", ink: "ECE6DA",
                               sub: "8E887F", accent: "E85436", second: "7894CC", tint: "2C2A28",
                               warn: "E0A83A", bad: "E85436", healing: "4A4744", track: "2C2A28")
        case .washi:
            return ThemeColors(bg: "F2EEE5", card: "EAE5DA", cardHigh: "8F897F", line: "F2EEE5", ink: "464442",
                               sub: "8F897F", accent: "DE4228", second: "223A68", tint: "E2DCD0",
                               warn: "B87A12", bad: "DE4228", healing: "C9C2B5", track: "E2DCD0")
        case .darkroom:
            return ThemeColors(bg: "141210", card: "241E1A", cardHigh: "2E2722", line: "3A322C", ink: "E9E2D6",
                               sub: "A89E92", accent: "D2232A", second: "A89E92", tint: "2E2722",
                               warn: "D9A441", bad: "FF7A45", healing: "8A7F73", track: "D3CABC")
        case .tobacco:
            return ThemeColors(bg: "16120D", card: "2A2118", cardHigh: "362B1F", line: "43372A", ink: "EEE3D0",
                               sub: "B5A68F", accent: "C8743A", second: "B5A68F", tint: "362B1F",
                               warn: "D9A441", bad: "D9573B", healing: "8C7E6A", track: "D9CBB3")
        }
    }
}

/// The chosen theme lives in the shared App Group defaults so the widgets match the app.
enum ThemeStore {
    static let key = "apsis.theme"
    static let defaults = UserDefaults(suiteName: AppGroup.id) ?? .standard

    static var current: AppTheme {
        get { AppTheme(rawValue: defaults.string(forKey: key) ?? "") ?? .nagori }
        set { defaults.set(newValue.rawValue, forKey: key) }
    }

    /// One-time move to the Nagori look when updating to 4.0.
    static func migrateToPrint() {
        let flag = "apsis.theme.v4"
        guard !defaults.bool(forKey: flag) else { return }
        defaults.set(true, forKey: flag)
        current = .nagori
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


/// Screen background: tiled paper in the Nagori look, a flat colour otherwise.
struct AppBackground: View {
    var body: some View {
        if Typeface.isNagori {
            Image("paper").resizable(resizingMode: .tile).ignoresSafeArea()
        } else {
            Palette.background.ignoresSafeArea()
        }
    }
}
