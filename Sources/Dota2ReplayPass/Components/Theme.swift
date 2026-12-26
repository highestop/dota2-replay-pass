import AppKit
import ReplayPassCore
import SwiftUI

/// Visual tokens. Saturated color is reserved for the match outcome; everything else stays neutral.
enum PassTheme {
    enum Panel {
        static let width: CGFloat = 580
        static let maxDefaultHeight: CGFloat = 720
        static let screenMargin: CGFloat = 64
        static let headerHeight: CGFloat = 52
    }

    static let panel = dynamic(light: 0xE8EAEA, dark: 0x141618)
    static let ticket = dynamic(light: 0xFFFFFF, dark: 0x23272B)
    static let control = dynamic(light: 0xD9DCDC, dark: 0x23272B)

    static let victory = dynamic(light: 0x1E7A4C, dark: 0x1F7048)
    static let defeat = dynamic(light: 0xB5382A, dark: 0x9C3327)
    static let neutral = dynamic(light: 0x5C656C, dark: 0x3B4147)
    /// Destructive icons need more contrast than the solid defeat stub.
    static let destructive = dynamic(light: 0xB5382A, dark: 0xF07A68)
    static let warning = dynamic(light: 0xB26A00, dark: 0xF0A83A)

    static func outcome(_ outcome: UserOutcome) -> Color {
        switch outcome {
        case .victory: return victory
        case .defeat: return defeat
        case .unknown: return neutral
        }
    }

    /// Smiley Sans covers Chinese, Latin, and numerals. Its slant matches the torn ticket edge.
    @MainActor static func font(_ size: CGFloat) -> Font {
        _ = AssetLoader.shared // registers the bundled font
        return .custom("SmileySans-Oblique", fixedSize: size)
    }

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(
                srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        })
    }
}
