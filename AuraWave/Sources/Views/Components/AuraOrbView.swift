import Foundation
import SwiftUI

struct AuraOrbView: View {
    let isPlaying: Bool
    let gradientHexes: [String]
    let bandName: String
    let frequencyHz: Double
    let isBrainwaveEnabled: Bool
    let symbolName: String
    var size: CGFloat = 216

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @ScaledMetric(relativeTo: .title3) private var symbolSize: CGFloat = 20

    /// True only while the orb should actually move.
    private var isAnimating: Bool {
        isPlaying && !reduceMotion && scenePhase == .active
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isAnimating)) { context in
            let elapsed = isAnimating ? context.date.timeIntervalSinceReferenceDate : 0.0
            orbCanvas(elapsed: elapsed)
        }
        .frame(width: size + 56, height: size + 56)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.45), value: isPlaying)
    }

    @ViewBuilder
    private func orbCanvas(elapsed: TimeInterval) -> some View {
        let breath = isAnimating ? (1.0 + 0.045 * sin(elapsed * 1.4)) : 1.0
        let rotationDegrees = isAnimating ? (elapsed * 14.0).truncatingRemainder(dividingBy: 360.0) : 0.0
        let primary = AuraTheme.primaryColor(from: gradientHexes)
        let secondary = AuraTheme.secondaryColor(from: gradientHexes)

        ZStack {
            ambientGlow(primary: primary, secondary: secondary, breath: breath)
            concentricWaveRings(secondary: secondary, elapsed: elapsed)
            coreSphere(primary: primary, secondary: secondary, rotationDegrees: rotationDegrees, breath: breath)
            centerReadout(secondary: secondary)
        }
    }

    private func ambientGlow(primary: Color, secondary: Color, breath: Double) -> some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [
                        secondary.opacity(isPlaying ? 0.44 : 0.24),
                        primary.opacity(isPlaying ? 0.22 : 0.12),
                        Color.clear
                    ],
                    center: .center,
                    startRadius: size * 0.18,
                    endRadius: size * 0.68
                )
            )
            .frame(width: size + 52, height: size + 52)
            .scaleEffect(breath)
    }

    private func concentricWaveRings(secondary: Color, elapsed: TimeInterval) -> some View {
        ZStack {
            ForEach(0..<3, id: \.self) { index in
                let offset = Double(index) / 3.0
                let cycle = isAnimating ? ((elapsed * 0.28 + offset).truncatingRemainder(dividingBy: 1.0)) : (0.2 + offset * 0.55)
                let ringScale = 0.78 + cycle * 0.52
                let ringOpacity = isAnimating ? max(0.0, (1.0 - cycle) * 0.42) : (0.14 - Double(index) * 0.035)

                Circle()
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                secondary.opacity(0.9),
                                AuraTheme.accentSecondary.opacity(0.6)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.4
                    )
                    .frame(width: size, height: size)
                    .scaleEffect(ringScale)
                    .opacity(ringOpacity)
            }
        }
    }

    private func coreSphere(
        primary: Color,
        secondary: Color,
        rotationDegrees: Double,
        breath: Double
    ) -> some View {
        ZStack {
            Circle()
                .fill(
                    AngularGradient(
                        colors: [
                            primary,
                            secondary,
                            AuraTheme.accent,
                            AuraTheme.accentSecondary.opacity(0.85),
                            primary
                        ],
                        center: .center
                    )
                )
                .frame(width: size * 0.74, height: size * 0.74)
                .rotationEffect(.degrees(rotationDegrees))
                .blur(radius: 10)
                .opacity(0.92)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color.white.opacity(0.20),
                            secondary.opacity(0.55),
                            primary.opacity(0.88),
                            AuraTheme.backgroundTop.opacity(0.92)
                        ],
                        center: .topLeading,
                        startRadius: 8,
                        endRadius: size * 0.46
                    )
                )
                .frame(width: size * 0.72, height: size * 0.72)
                .overlay(
                    Circle()
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.45),
                                    Color.white.opacity(0.08)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.2
                        )
                )
                .shadow(color: secondary.opacity(isPlaying ? 0.5 : 0.25), radius: 22, x: 0, y: 10)
        }
        .scaleEffect(breath)
    }

    private func centerReadout(secondary: Color) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbolName)
                .font(.system(size: symbolSize, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.92))

            if isBrainwaveEnabled {
                Text(AuraFormat.formatFrequency(frequencyHz))
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(AuraTheme.textPrimary)

                Text(bandName)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background(
                        Capsule()
                            .fill(secondary.opacity(0.35))
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(Color.white.opacity(0.28), lineWidth: 0.8)
                    )
            } else {
                Text("Tự nhiên")
                    .font(.headline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(AuraTheme.textPrimary)

                Text("Tắt sóng não")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(AuraTheme.textSecondary)
            }
        }
    }
}
