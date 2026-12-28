import SwiftUI

/// Physical Vinyl LP Cardboard Sleeve with a real satin black vinyl disc peeking out the right edge.
/// Hovering smoothly slides the vinyl further out of its paper sleeve; clicking puts it on the turntable.
struct PhysicalVinylSleeve: View {
    let title: String
    let subtitle: String
    let artworkURLString: String?
    var localFilePath: String? = nil
    var sleeveSize: CGFloat = 236
    var isPlaying: Bool = false
    var isPlayable: Bool = true
    var onTap: () -> Void

    @State private var isHovered = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 14) {
            ZStack(alignment: .leading) {
                // Peeking black vinyl LP emerging cleanly from the right edge of the cardboard sleeve (Scheme D proportion!)
                peekingVinylDisc(diameter: sleeveSize * 0.94)
                    .offset(x: isPlaying ? sleeveSize * 0.68 : (isHovered ? sleeveSize * 0.64 : sleeveSize * 0.54))
                    .rotationEffect(.degrees(isPlaying ? 45 : (isHovered ? 16 : 0)))
                    .animation(.spring(response: 0.52, dampingFraction: 0.74), value: isHovered)
                    .animation(.spring(response: 0.52, dampingFraction: 0.74), value: isPlaying)

                // Square Physical Cardboard Vinyl Record Sleeve
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(colorScheme == .dark ? Color(white: 0.13) : Color(red: 0.96, green: 0.95, blue: 0.93))

                    if (localFilePath != nil && !(localFilePath?.isEmpty ?? true)) || (artworkURLString != nil && !(artworkURLString?.isEmpty ?? true)) {
                        StudioArtworkImage(urlString: artworkURLString, localFilePath: localFilePath) {
                            blankStudioSleeve
                        }
                        .frame(width: sleeveSize, height: sleeveSize)
                        .clipped()
                    } else {
                        blankStudioSleeve
                    }

                    // Authentic vinyl sleeve left spine fold highlight & subtle paper ring wear
                    HStack(spacing: 0) {
                        LinearGradient(
                            colors: [Color.white.opacity(0.32), Color.black.opacity(0.14), .clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: 10)
                        Spacer()
                        // Subtle shadow at right opening lip of sleeve
                        LinearGradient(
                            colors: [.clear, Color.black.opacity(0.18)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: 6)
                    }

                    // Hover / Playing floating crystal glass play orb in center of artwork
                    if isHovered || isPlaying {
                        ZStack {
                            Circle()
                                .fill(Color.black.opacity(0.36))
                                .frame(width: 58, height: 58)
                                .liquidGlassSurface(in: Circle(), style: .clear, interactive: false, specularIntensity: 1.3)

                            if isPlaying && !isHovered {
                                AcousticEqualizerBars(
                                    barCount: 3,
                                    barWidth: 3,
                                    maxHeight: 20,
                                    spacing: 3,
                                    isAnimating: true,
                                    color: .white
                                )
                            } else {
                                Image(systemName: isPlaying ? "pause.fill" : (isPlayable ? "play.fill" : "arrow.clockwise"))
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundStyle(.white)
                                    .offset(x: isPlaying || !isPlayable ? 0 : 2)
                            }
                        }
                        .transition(.scale(scale: 0.78).combined(with: .opacity))
                    }
                }
                .frame(width: sleeveSize, height: sleeveSize)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.45), Color.black.opacity(0.16)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.9
                        )
                )
                .shadow(
                    color: Color.black.opacity(colorScheme == .dark ? 0.52 : 0.22),
                    radius: isHovered ? 24 : 16,
                    x: -2,
                    y: isHovered ? 14 : 10
                )
            }
            // Reserve horizontal space cleanly so the sleeve + peeking vinyl stay optically centered under the VU meter
            .padding(.trailing, sleeveSize * 0.48)
            .scaleEffect(isHovered ? 1.022 : 1.0)
            .animation(LiquidMotion.glassSwell, value: isHovered)
            .contentShape(Rectangle())
            .onHover { hovering in
                withAnimation(LiquidMotion.glassSwap) { isHovered = hovering }
            }
            .onTapGesture {
                onTap()
            }

            // Minimal 2-line editorial caption (no box, no clutter)
            if !title.isEmpty {
                VStack(spacing: 3) {
                    Text(title)
                        .font(.system(size: 14.5, weight: .semibold, design: .rounded))
                        .lineLimit(1)
                    if !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: sleeveSize + 40)
            }
        }
    }

    private func peekingVinylDisc(diameter: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(white: 0.13), Color(white: 0.045), Color(white: 0.09), Color(white: 0.035)],
                        center: .center,
                        startRadius: diameter * 0.18,
                        endRadius: diameter * 0.5
                    )
                )
            // Fine outer grooves on the peeking disc
            ForEach(0..<18, id: \.self) { i in
                let inset = CGFloat(i) * (diameter * 0.016) + 5
                Circle()
                    .strokeBorder(Color.white.opacity(i % 3 == 0 ? 0.11 : 0.045), lineWidth: 0.65)
                    .padding(inset)
            }
            // Diagonal silk sheen on peeking vinyl
            Circle()
                .fill(
                    AngularGradient(
                        colors: [.clear, Color.white.opacity(0.28), .clear, .clear, Color.white.opacity(0.20), .clear],
                        center: .center,
                        angle: .degrees(-36)
                    )
                )
                .blendMode(.plusLighter)

            // Vintage cream vinyl center label & spindle hole peeking out (Scheme D detail!)
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.96, green: 0.93, blue: 0.86), Color(red: 0.89, green: 0.85, blue: 0.77)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: diameter * 0.38, height: diameter * 0.38)
                .overlay(
                    Circle()
                        .strokeBorder(Color.black.opacity(0.14), lineWidth: 0.9)
                )
                .overlay(
                    Circle()
                        .strokeBorder(Color.black.opacity(0.08), lineWidth: 0.7)
                        .padding(6)
                )
                .overlay(
                    Circle()
                        .fill(Color(white: 0.16))
                        .frame(width: 8, height: 8)
                )

            Circle()
                .strokeBorder(Color.white.opacity(0.24), lineWidth: 0.8)
        }
        .frame(width: diameter, height: diameter)
        .shadow(color: .black.opacity(0.32), radius: 10, x: 4, y: 5)
    }

    private var blankStudioSleeve: some View {
        ZStack {
            LinearGradient(
                colors: colorScheme == .dark
                    ? [Color(white: 0.17), Color(white: 0.11)]
                    : [Color(red: 0.975, green: 0.968, blue: 0.955), Color(red: 0.915, green: 0.905, blue: 0.888)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Minimalist embossed white-label studio sleeve (zero Chinese clutter!)
            VStack(spacing: 12) {
                Circle()
                    .strokeBorder(Color.primary.opacity(0.14), lineWidth: 1.2)
                    .frame(width: sleeveSize * 0.36, height: sleeveSize * 0.36)
                    .overlay(
                        Image(systemName: "plus")
                            .font(.system(size: 22, weight: .ultraLight))
                            .foregroundStyle(.secondary)
                    )

                Text("LP · 33⅓")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .tracking(2.4)
                    .foregroundStyle(.tertiary)
            }
        }
    }
}

/// Interactive Cover-Flow Vinyl Sleeve Showcase for the right half of the turntable console.
/// Zero Chinese prose, zero SaaS white boxes — pure tactile physical album art sleeves.
struct VinylSleeveRackView: View {
    let items: [HistoryItem]
    @ObservedObject var player: AudioPlayerService
    var sleeveSize: CGFloat = 204
    let onSelectItem: (HistoryItem) -> Void
    let onTapEmptySleeve: () -> Void

    @State private var activeIndex: Int = 0
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 12) {
            if items.isEmpty {
                PhysicalVinylSleeve(
                    title: "",
                    subtitle: "",
                    artworkURLString: nil,
                    sleeveSize: sleeveSize,
                    isPlaying: false,
                    isPlayable: true,
                    onTap: onTapEmptySleeve
                )
            } else {
                let safeIndex = min(max(activeIndex, 0), items.count - 1)
                let current = items[safeIndex]
                let subtitle = [
                    current.format.shortLabel,
                    current.durationSeconds.map { TimeFormatting.formatCompact($0) }
                ].compactMap { $0 }.joined(separator: " · ")

                ZStack {
                    // Subtle stacked vinyl sleeves peeking behind when library has >1 records
                    if items.count > 1 {
                        let nextIdx = (safeIndex + 1) % items.count
                        let nextItem = items[nextIdx]
                        ArtworkView(
                            urlString: nextItem.thumbnailURL,
                            width: sleeveSize * 0.84,
                            height: sleeveSize * 0.84,
                            cornerRadius: 9,
                            shadowColor: .black.opacity(0.16),
                            shadowRadius: 10
                        )
                        .opacity(0.45)
                        .rotationEffect(.degrees(5.5))
                        .offset(x: 38, y: -10)
                        .onTapGesture {
                            withAnimation(LiquidMotion.glassLens) {
                                activeIndex = nextIdx
                            }
                        }
                    }

                    PhysicalVinylSleeve(
                        title: current.title,
                        subtitle: subtitle,
                        artworkURLString: current.thumbnailURL,
                        localFilePath: current.filePath,
                        sleeveSize: sleeveSize,
                        isPlaying: player.isPlayingFile(current.filePath),
                        isPlayable: current.fileExists,
                        onTap: { onSelectItem(current) }
                    )
                    .id(current.id)
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .scale(scale: 0.94)),
                        removal: .opacity.combined(with: .scale(scale: 0.96))
                    ))
                }
                .animation(LiquidMotion.glassLens, value: safeIndex)

                // Ultra-minimal shelf switcher dots + arrows only if > 1 record
                if items.count > 1 {
                    HStack(spacing: 12) {
                        Button {
                            withAnimation(LiquidMotion.glassLens) {
                                activeIndex = (safeIndex - 1 + items.count) % items.count
                            }
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .frame(width: 26, height: 26)
                                .liquidGlassSurface(in: Circle(), style: .clear, interactive: true, specularIntensity: 0.9)
                        }
                        .buttonStyle(.plain)

                        Text("\(safeIndex + 1) / \(items.count)")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)

                        Button {
                            withAnimation(LiquidMotion.glassLens) {
                                activeIndex = (safeIndex + 1) % items.count
                            }
                        } label: {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .frame(width: 26, height: 26)
                                .liquidGlassSurface(in: Circle(), style: .clear, interactive: true, specularIntensity: 0.9)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .onChange(of: items.count) { _, newCount in
            if activeIndex >= newCount { activeIndex = 0 }
        }
    }
}
