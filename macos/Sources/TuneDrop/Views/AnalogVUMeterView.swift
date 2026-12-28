import SwiftUI

enum VUMeterState: Equatable {
    case idle
    case parsing
    case ready
    case downloading(progress: Double)
    case playing
}

/// Transparent Smoked-Crystal Analog VU Meter inspired by Bang & Olufsen / Braun optical instrumentation.
/// Blends seamlessly into both Light brushed-silver and Dark brushed-obsidian decks with zero clashing backdrop!
struct AnalogVUMeterView: View {
    let state: VUMeterState
    var height: CGFloat = 104

    @Environment(\.colorScheme) private var colorScheme
    @State private var needleNormalized: Double = 0.04 // 0.0 (-20 dB) ... 1.0 (+3 dB)

    // Angle sweep from -42° (-20 dB) to +42° (+3 dB)
    private let minAngleDeg: Double = -42.0
    private let maxAngleDeg: Double = 42.0

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)

        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate

            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height

                ZStack {
                    // 1. Ultra-clean transparent crystal glass housing (inherits brushed deck seamlessly!)
                    shape
                        .fill(
                            LinearGradient(
                                colors: colorScheme == .dark
                                    ? [Color.white.opacity(0.055), Color.white.opacity(0.022), Color.black.opacity(0.14)]
                                    : [Color.white.opacity(0.38), Color.white.opacity(0.18), Color.black.opacity(0.035)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                    // 2. Subtle inner recessed optical bevel shadow
                    shape
                        .strokeBorder(
                            Color.black.opacity(colorScheme == .dark ? 0.42 : 0.12),
                            lineWidth: 3.5
                        )
                        .blur(radius: 3)
                        .offset(y: 1.5)
                        .clipShape(shape)

                    // 3. Etched transparent decibel arc, calibrated ticks, red peak band & adaptive precision needle
                    Canvas { ctx, size in
                        let pivot = CGPoint(x: size.width * 0.5, y: size.height * 1.92)
                        let arcRadius = min(size.width * 0.62, size.height * 1.48)
                        let isDark = (colorScheme == .dark)

                        let primaryInk = isDark ? Color.white : Color(white: 0.14)
                        let redPeak = isDark
                            ? Color(red: 1.0, green: 0.34, blue: 0.30)
                            : Color(red: 0.80, green: 0.16, blue: 0.14)

                        // Normal range arc (-20 dB to 0 dB -> norm 0.0 ... 0.74)
                        let normalArc = arcPath(center: pivot, radius: arcRadius, startNorm: 0.0, endNorm: 0.74)
                        ctx.stroke(normalArc, with: .color(primaryInk.opacity(isDark ? 0.55 : 0.72)), lineWidth: 1.35)

                        // Peak / overload crimson arc (0 dB to +3 dB -> norm 0.74 ... 1.0)
                        let redArc = arcPath(center: pivot, radius: arcRadius, startNorm: 0.74, endNorm: 1.0)
                        ctx.stroke(redArc, with: .color(redPeak.opacity(0.92)), lineWidth: 2.4)

                        // Calibrated scale ticks: (normalized position, label, isMajor, isRed)
                        let ticks: [(Double, String?, Bool, Bool)] = [
                            (0.00, "-20", true, false),
                            (0.10, nil, false, false),
                            (0.20, "-10", true, false),
                            (0.30, nil, false, false),
                            (0.40, "-7", false, false),
                            (0.50, "-5", true, false),
                            (0.62, "-3", false, false),
                            (0.74, "0", true, false),
                            (0.83, "+1", false, true),
                            (0.91, nil, false, true),
                            (1.00, "+3", true, true)
                        ]

                        for (norm, label, isMajor, isRed) in ticks {
                            let rad = angleRadians(for: norm)
                            let innerR = arcRadius - (isMajor ? 7.5 : 4.5)
                            let outerR = arcRadius + (isMajor ? 5.5 : 3.0)
                            let p1 = CGPoint(x: pivot.x + CGFloat(sin(rad)) * innerR, y: pivot.y - CGFloat(cos(rad)) * innerR)
                            let p2 = CGPoint(x: pivot.x + CGFloat(sin(rad)) * outerR, y: pivot.y - CGFloat(cos(rad)) * outerR)
                            var tickPath = Path()
                            tickPath.move(to: p1)
                            tickPath.addLine(to: p2)

                            let color = isRed ? redPeak : primaryInk
                            let alpha = isMajor ? (isDark ? 0.86 : 0.88) : (isDark ? 0.48 : 0.55)
                            ctx.stroke(tickPath, with: .color(color.opacity(alpha)), lineWidth: isMajor ? 1.35 : 0.85)

                            if let label {
                                let textR = arcRadius + 16.5
                                let pt = CGPoint(x: pivot.x + CGFloat(sin(rad)) * textR, y: pivot.y - CGFloat(cos(rad)) * textR)
                                let resolved = ctx.resolve(
                                    Text(label)
                                        .font(.system(size: isMajor ? 11.5 : 9.5, weight: isMajor ? .semibold : .medium, design: .rounded))
                                        .foregroundColor(color.opacity(isDark ? 0.82 : 0.84))
                                )
                                ctx.draw(resolved, at: pt, anchor: .center)
                            }
                        }

                        // Center "dB" etched legend
                        let dbLabel = ctx.resolve(
                            Text("dB")
                                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                .foregroundColor(primaryInk.opacity(isDark ? 0.48 : 0.58))
                        )
                        ctx.draw(dbLabel, at: CGPoint(x: size.width * 0.5, y: size.height * 0.69), anchor: .center)

                        // Adaptive precision physical needle (silver-white in dark mode, anodized dark graphite in light mode)
                        let needleRad = angleRadians(for: needleNormalized)
                        let needleTipR = arcRadius + 8.5
                        let tip = CGPoint(
                            x: pivot.x + CGFloat(sin(needleRad)) * needleTipR,
                            y: pivot.y - CGFloat(cos(needleRad)) * needleTipR
                        )
                        let baseR = arcRadius * 0.34
                        let basePt = CGPoint(
                            x: pivot.x + CGFloat(sin(needleRad)) * baseR,
                            y: pivot.y - CGFloat(cos(needleRad)) * baseR
                        )

                        let inPeakZone = needleNormalized >= 0.74
                        let needleColor: Color = inPeakZone
                            ? redPeak
                            : (isDark ? Color(white: 0.94) : Color(white: 0.12))

                        var shadowPath = Path()
                        shadowPath.move(to: CGPoint(x: basePt.x + 2.0, y: basePt.y + 2.5))
                        shadowPath.addLine(to: CGPoint(x: tip.x + 2.0, y: tip.y + 2.5))
                        ctx.stroke(shadowPath, with: .color(Color.black.opacity(isDark ? 0.36 : 0.16)), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))

                        var needlePath = Path()
                        needlePath.move(to: basePt)
                        needlePath.addLine(to: tip)
                        ctx.stroke(needlePath, with: .color(needleColor), style: StrokeStyle(lineWidth: 1.75, lineCap: .round))
                    }

                    // 4. Delicate curved optical glass reflection highlight across top edge
                    LinearGradient(
                        colors: [
                            Color.white.opacity(colorScheme == .dark ? 0.12 : 0.42),
                            Color.white.opacity(colorScheme == .dark ? 0.02 : 0.08),
                            Color.clear
                        ],
                        startPoint: .top,
                        endPoint: .center
                    )
                    .clipShape(shape)
                    .allowsHitTesting(false)

                    // 5. Hairline crystal glass rim border
                    shape
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(colorScheme == .dark ? 0.22 : 0.85),
                                    Color.white.opacity(colorScheme == .dark ? 0.06 : 0.25),
                                    Color.black.opacity(colorScheme == .dark ? 0.32 : 0.10)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.0
                        )
                        .allowsHitTesting(false)
                }
                .frame(width: w, height: h)
                .onChange(of: timeline.date) { oldDate, newDate in
                    let dt = min(max(newDate.timeIntervalSince(oldDate), 0), 0.05)
                    let target = targetNeedleLevel(at: t)
                    let speed: Double = target > needleNormalized ? 11.5 : 5.2
                    needleNormalized += (target - needleNormalized) * min(1.0, dt * speed)
                }
            }
            .frame(height: height)
        }
    }

    private func angleRadians(for norm: Double) -> Double {
        let clamped = min(max(norm, -0.02), 1.04)
        let deg = minAngleDeg + clamped * (maxAngleDeg - minAngleDeg)
        return deg * .pi / 180.0
    }

    private func arcPath(center: CGPoint, radius: CGFloat, startNorm: Double, endNorm: Double) -> Path {
        let startDeg = -90.0 + minAngleDeg + startNorm * (maxAngleDeg - minAngleDeg)
        let endDeg = -90.0 + minAngleDeg + endNorm * (maxAngleDeg - minAngleDeg)
        var p = Path()
        p.addArc(center: center, radius: radius, startAngle: .degrees(startDeg), endAngle: .degrees(endDeg), clockwise: false)
        return p
    }

    private func targetNeedleLevel(at t: Double) -> Double {
        switch state {
        case .idle:
            return 0.06 + 0.012 * sin(t * 1.6)
        case .parsing:
            let wave = 0.5 + 0.5 * sin(t * 3.8) * cos(t * 1.9)
            return 0.28 + 0.44 * wave
        case .ready:
            return 0.16 + 0.02 * sin(t * 2.1)
        case .downloading(let progress):
            let flutter = 0.08 * sin(t * 9.5) + 0.05 * cos(t * 14.2)
            return min(0.94, max(0.35, 0.45 + progress * 0.36 + flutter))
        case .playing:
            let beat = pow(max(0, sin(t * 4.6)), 2.0) * 0.34
            let mid = (0.5 + 0.5 * sin(t * 7.3 + 0.8)) * 0.22
            let shimmer = (0.5 + 0.5 * cos(t * 13.1)) * 0.12
            return min(0.96, 0.28 + beat + mid + shimmer)
        }
    }
}
