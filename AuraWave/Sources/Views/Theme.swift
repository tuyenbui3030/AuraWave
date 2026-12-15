import SwiftUI
import UIKit

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        let scanned = Scanner(string: cleaned).scanHexInt64(&int)

        let a, r, g, b: UInt64
        if scanned {
            switch cleaned.count {
            case 3:
                (a, r, g, b) = (
                    255,
                    (int >> 8) * 17,
                    (int >> 4 & 0xF) * 17,
                    (int & 0xF) * 17
                )
            case 6:
                (a, r, g, b) = (
                    255,
                    int >> 16,
                    int >> 8 & 0xFF,
                    int & 0xFF
                )
            case 8:
                (a, r, g, b) = (
                    int >> 24,
                    int >> 16 & 0xFF,
                    int >> 8 & 0xFF,
                    int & 0xFF
                )
            default:
                (a, r, g, b) = (255, 124, 108, 246)
            }
        } else {
            (a, r, g, b) = (255, 124, 108, 246)
        }

        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: Double(a) / 255.0
        )
    }
}

extension Color {
    /// Returns the color blended toward black by `amount` (0 = unchanged, 1 = black).
    func darkened(by amount: Double) -> Color {
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard ui.getRed(&r, green: &g, blue: &b, alpha: &a) else { return self }
        let f = CGFloat(1.0 - min(max(amount, 0.0), 1.0))
        return Color(.sRGB, red: Double(r * f), green: Double(g * f), blue: Double(b * f), opacity: Double(a))
    }
}

enum AuraTheme {
    static let backgroundTop = Color(hex: "070A17")
    static let backgroundMid = Color(hex: "0E1229")
    static let backgroundBottom = Color(hex: "161336")

    static let cardFill = Color.white.opacity(0.065)
    static let cardFillElevated = Color.white.opacity(0.10)
    static let cardBorder = Color.white.opacity(0.12)
    static let cardBorderHighlight = Color.white.opacity(0.26)
    static let tabBarBackground = Color(hex: "0A0D1F")

    static let accent = Color(hex: "7C6CF6")
    static let accentSecondary = Color(hex: "38D0E0")
    static let success = Color(hex: "2EC4B6")
    static let warning = Color(hex: "F59E0B")
    static let danger = Color(hex: "EF4444")

    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.74)
    static let textMuted = Color.white.opacity(0.48)

    static let backgroundGradient = LinearGradient(
        colors: [backgroundTop, backgroundMid, backgroundBottom],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let accentGradient = LinearGradient(
        colors: [accent, accentSecondary],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static func primaryColor(from hexes: [String]) -> Color {
        if let first = hexes.first {
            return Color(hex: first)
        }
        return accent
    }

    static func secondaryColor(from hexes: [String]) -> Color {
        if let last = hexes.last {
            return Color(hex: last)
        }
        return accentSecondary
    }

    static func modeGradient(
        from hexes: [String],
        startPoint: UnitPoint = .topLeading,
        endPoint: UnitPoint = .bottomTrailing
    ) -> LinearGradient {
        let colors: [Color]
        if hexes.count >= 2 {
            colors = hexes.map { Color(hex: $0) }
        } else if let only = hexes.first {
            colors = [Color(hex: only), accent]
        } else {
            colors = [accent, accentSecondary]
        }
        return LinearGradient(colors: colors, startPoint: startPoint, endPoint: endPoint)
    }
}

extension AuraTheme {
    /// Mode gradient darkened for use as a full-screen background.
    static func darkenedModeGradient(
        from hexes: [String],
        amount: Double = 0.5,
        startPoint: UnitPoint = .top,
        endPoint: UnitPoint = .bottom
    ) -> LinearGradient {
        let base: [String] = hexes.count >= 2 ? hexes : ["1E1B4B", "4338CA"]
        return LinearGradient(
            colors: base.map { Color(hex: $0).darkened(by: amount) },
            startPoint: startPoint,
            endPoint: endPoint
        )
    }
}

struct GlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 20
    var padding: CGFloat = 16
    var fillColor: Color = AuraTheme.cardFill
    var strokeColor: Color = AuraTheme.cardBorder

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(fillColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(strokeColor, lineWidth: 1)
            )
    }
}

struct AuraBackgroundView: View {
    let accentHexes: [String]

    var body: some View {
        ZStack {
            AuraTheme.backgroundGradient
                .ignoresSafeArea()

            RadialGradient(
                colors: [
                    AuraTheme.secondaryColor(from: accentHexes).opacity(0.22),
                    Color.clear
                ],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 340
            )
            .ignoresSafeArea()

            RadialGradient(
                colors: [
                    AuraTheme.accent.opacity(0.14),
                    Color.clear
                ],
                center: .bottomLeading,
                startRadius: 10,
                endRadius: 320
            )
            .ignoresSafeArea()
        }
    }
}

extension View {
    func glassCard(
        cornerRadius: CGFloat = 20,
        padding: CGFloat = 16,
        fillColor: Color = AuraTheme.cardFill,
        strokeColor: Color = AuraTheme.cardBorder
    ) -> some View {
        modifier(
            GlassCardModifier(
                cornerRadius: cornerRadius,
                padding: padding,
                fillColor: fillColor,
                strokeColor: strokeColor
            )
        )
    }

    /// Guarantees a hit area of at least 44x44 pt.
    func minTapTarget() -> some View {
        frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
    }

    func auraBackground(accentHexes: [String] = []) -> some View {
        background(AuraBackgroundView(accentHexes: accentHexes))
    }
}

enum AuraFormat {
    static func formatDuration(seconds: Int) -> String {
        let clamped = max(seconds, 0)
        let hours = clamped / 3600
        let minutes = (clamped % 3600) / 60
        let secs = clamped % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%02d:%02d", minutes, secs)
    }

    static func formatFrequency(_ hz: Double) -> String {
        String(format: "%.1f Hz", hz)
    }

    static func formatPercent(_ value: Double) -> String {
        let clamped = min(max(value, 0.0), 1.0)
        return "\(Int((clamped * 100.0).rounded()))%"
    }

    static func greetingForCurrentHour(date: Date = Date()) -> String {
        let hour = Calendar.current.component(.hour, from: date)
        switch hour {
        case 5...11:
            return "Chào buổi sáng"
        case 12...17:
            return "Chào buổi chiều"
        case 18...21:
            return "Chào buổi tối"
        default:
            return "Chúc ngủ ngon"
        }
    }
}

enum AuraHaptics {
    @MainActor
    static func lightImpact(enabled: Bool) {
        guard enabled else { return }
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
    }
}
