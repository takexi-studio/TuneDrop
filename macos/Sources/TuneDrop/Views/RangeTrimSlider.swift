import SwiftUI

/// Refined studio waveform trim timeline with expanding crystal-clear Liquid Glass lens thumbs.
struct RangeTrimSlider: View {
    @Binding var startSeconds: Double
    @Binding var endSeconds: Double
    let totalDuration: Double
    var accentColor: Color? = nil
    var onChanged: (() -> Void)? = nil

    @State private var draggingStart = false
    @State private var draggingEnd = false
    @Environment(\.colorScheme) private var colorScheme

    private let minGap: Double = 1.0
    private let trackHeight: CGFloat = 48

    private let barHeights: [CGFloat] = [
        0.26, 0.42, 0.64, 0.52, 0.36, 0.78, 0.62, 0.44, 0.32, 0.72,
        0.88, 0.60, 0.46, 0.68, 0.82, 0.38, 0.54, 0.90, 0.72, 0.42,
        0.58, 0.78, 0.50, 0.34, 0.66, 0.92, 0.64, 0.48, 0.76, 0.56,
        0.40, 0.84, 0.68, 0.44, 0.62, 0.86, 0.58, 0.38, 0.66, 0.50,
        0.74, 0.60, 0.42, 0.80, 0.68, 0.46, 0.54, 0.36, 0.62, 0.48,
        0.72, 0.54, 0.38, 0.44, 0.30, 0.24
    ]

    private var activeFill: Color {
        accentColor ?? StudioTone.prominentFill(for: colorScheme)
    }

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let horizontalInset: CGFloat = 18
                let usableWidth = max(1, geo.size.width - horizontalInset * 2)
                let safeTotal = max(1, totalDuration)
                let startFrac = min(max(startSeconds / safeTotal, 0), 1)
                let endFrac = min(max(endSeconds / safeTotal, 0), 1)

                let startX = horizontalInset + CGFloat(startFrac) * usableWidth
                let endX = horizontalInset + CGFloat(endFrac) * usableWidth

                ZStack(alignment: .leading) {
                    // Ultra-clean frosted waveform channel
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.04))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.11 : 0.65), lineWidth: 0.9)
                        )
                        .frame(height: trackHeight)
                        .overlay(
                            HStack(spacing: 3) {
                                ForEach(0..<barHeights.count, id: \.self) { idx in
                                    let barFrac = Double(idx) / Double(max(1, barHeights.count - 1))
                                    let inRange = barFrac >= startFrac && barFrac <= endFrac
                                    Capsule()
                                        .fill(
                                            inRange
                                                ? activeFill.opacity(colorScheme == .dark ? 0.88 : 0.82)
                                                : Color.primary.opacity(colorScheme == .dark ? 0.14 : 0.12)
                                        )
                                        .frame(maxWidth: .infinity)
                                        .frame(height: trackHeight * 0.66 * barHeights[idx])
                                }
                            }
                            .padding(.horizontal, horizontalInset)
                        )

                    // Subtle crystalline highlight window over selected region
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(activeFill.opacity(colorScheme == .dark ? 0.10 : 0.08))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [
                                            Color.white.opacity(colorScheme == .dark ? 0.45 : 0.90),
                                            activeFill.opacity(0.45)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ),
                                    lineWidth: 1.2
                                )
                        )
                        .frame(width: max(8, endX - startX), height: trackHeight)
                        .offset(x: startX)

                    // Left glass lens handle
                    lensThumb(isActive: draggingStart, timestamp: startSeconds)
                        .position(x: startX, y: trackHeight / 2)
                        .zIndex(draggingStart ? 4 : 2)
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    if !draggingStart {
                                        withAnimation(LiquidMotion.glassSwell) { draggingStart = true }
                                    }
                                    let raw = Double((value.location.x - horizontalInset) / usableWidth) * safeTotal
                                    let clamped = min(max(0, raw), max(0, endSeconds - minGap))
                                    startSeconds = clamped.rounded()
                                    onChanged?()
                                }
                                .onEnded { _ in
                                    withAnimation(LiquidMotion.glassSwell) { draggingStart = false }
                                }
                        )

                    // Right glass lens handle
                    lensThumb(isActive: draggingEnd, timestamp: endSeconds)
                        .position(x: endX, y: trackHeight / 2)
                        .zIndex(draggingEnd ? 4 : 2)
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    if !draggingEnd {
                                        withAnimation(LiquidMotion.glassSwell) { draggingEnd = true }
                                    }
                                    let raw = Double((value.location.x - horizontalInset) / usableWidth) * safeTotal
                                    let clamped = max(min(safeTotal, raw), min(safeTotal, startSeconds + minGap))
                                    endSeconds = clamped.rounded()
                                    onChanged?()
                                }
                                .onEnded { _ in
                                    withAnimation(LiquidMotion.glassSwell) { draggingEnd = false }
                                }
                        )
                }
            }
            .frame(height: trackHeight + 8)

            HStack {
                Text("00:00")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.tertiary)
                Spacer()
                Text(
                    startSeconds > 0.5 || endSeconds < totalDuration - 0.5
                        ? "\(TimeFormatting.formatCompact(startSeconds)) – \(TimeFormatting.formatCompact(endSeconds))  ·  \(Int(max(0, endSeconds - startSeconds).rounded()))s"
                        : "FULL · \(TimeFormatting.formatCompact(totalDuration))"
                )
                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
                .contentTransition(.numericText())
                Spacer()
                Text(TimeFormatting.formatCompact(totalDuration))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.tertiary)
            }
        }
    }

    private func lensThumb(isActive: Bool, timestamp: Double) -> some View {
        let width: CGFloat = isActive ? 34 : 14
        let height: CGFloat = isActive ? (trackHeight + 12) : (trackHeight - 4)
        let shape = Capsule()

        return ZStack {
            if isActive {
                Text(TimeFormatting.formatCompact(timestamp))
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .liquidGlassSurface(in: Capsule(), style: .regular, interactive: false, specularIntensity: 1.2)
                    .shadow(color: .black.opacity(0.16), radius: 8, y: 3)
                    .offset(y: -(height / 2 + 18))
                    .transition(.scale(scale: 0.72).combined(with: .opacity))
            }

            ZStack {
                if isActive {
                    shape
                        .fill(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.35))
                        .frame(width: width, height: height)
                        .liquidGlassSurface(in: shape, style: .clear, interactive: true, specularIntensity: 1.45)
                        .overlay(
                            Capsule()
                                .fill(Color.primary.opacity(0.65))
                                .frame(width: 2, height: 18)
                        )
                } else {
                    shape
                        .fill(colorScheme == .dark ? Color.white.opacity(0.92) : Color.white)
                        .frame(width: width, height: height)
                        .overlay(
                            shape.strokeBorder(Color.black.opacity(colorScheme == .dark ? 0.15 : 0.12), lineWidth: 0.75)
                        )
                        .overlay(
                            Capsule()
                                .fill(Color.black.opacity(0.32))
                                .frame(width: 2, height: 14)
                        )
                }
            }
            .shadow(color: .black.opacity(isActive ? 0.28 : 0.16), radius: isActive ? 10 : 4, y: 2)
        }
        .animation(LiquidMotion.glassSwell, value: isActive)
    }
}
