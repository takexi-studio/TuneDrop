import SwiftUI

/// Scheme A Frameless Synchronized Lyrics Stage printed directly onto the brushed-aluminum deck
/// right next to the giant spinning Scheme C Turntable.
/// - Zero boxes, zero cards, pure editorial typography with soft top/bottom fade masks
/// - Active line focuses smoothly; clicking any line seeks playback & sweeps the S-curved tonearm!
struct VinylLyricsStageView: View {
    let trackTitle: String
    let lyrics: TrackLyrics?
    let isLoading: Bool
    let currentTime: Double
    let accentColor: Color?
    var isEnglish: Bool = false
    let onSeek: (Double) -> Void
    let onManualSearch: (String) -> Void
    let onSwitchToSleeve: () -> Void

    @State private var isEditingQuery = false
    @State private var manualQueryText = ""
    @State private var hoveredLineID: Int? = nil
    @Environment(\.colorScheme) private var colorScheme

    private var activeIndex: Int {
        guard let lyrics, lyrics.isSynced, !lyrics.lines.isEmpty else { return -1 }
        var idx = -1
        for (i, line) in lyrics.lines.enumerated() {
            if line.time <= currentTime + 0.18 {
                idx = i
            } else {
                break
            }
        }
        return max(0, idx)
    }

    var body: some View {
        VStack(spacing: 10) {
            // Ultra-minimal floating header bar: Track title + Search tweak + Sleeve/Lyrics toggle
            HStack(spacing: 8) {
                if isEditingQuery {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                        TextField(isEnglish ? "Title & Artist" : "输入 歌名 歌手", text: $manualQueryText)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12, design: .rounded))
                            .onSubmit {
                                submitManualQuery()
                            }
                        Button {
                            submitManualQuery()
                        } label: {
                            Image(systemName: "arrow.right.circle.fill")
                                .font(.system(size: 14))
                                .foregroundStyle(.primary)
                        }
                        .buttonStyle(.plain)
                        Button {
                            withAnimation(LiquidMotion.glassSwap) { isEditingQuery = false }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 28)
                    .liquidGlassSurface(in: Capsule(), style: .regular, interactive: false)
                } else {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(lyrics?.matchedTitle.isEmpty == false ? lyrics!.matchedTitle : trackTitle)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .lineLimit(1)
                        if let artist = lyrics?.matchedArtist, !artist.isEmpty {
                            Text(artist)
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }

                    Spacer(minLength: 8)

                    Button {
                        manualQueryText = trackTitle
                        withAnimation(LiquidMotion.glassSwap) { isEditingQuery = true }
                    } label: {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 26, height: 26)
                            .liquidGlassSurface(in: Circle(), style: .clear, interactive: true, specularIntensity: 0.8)
                    }
                    .buttonStyle(.plain)
                    .help(isEnglish ? "Search lyrics manually" : "手动搜索调整歌词")

                    StageModeSwitchPill(isLyricsActive: true, isEnglish: isEnglish, onSelectSleeve: onSwitchToSleeve, onSelectLyrics: {})
                }
            }
            .padding(.horizontal, 2)

            // Main Frameless Lyrics Body
            Group {
                if isLoading {
                    VStack(spacing: 12) {
                        ProgressView().controlSize(.small)
                        Text(isEnglish ? "Matching synced lyrics…" : "正在匹配同步歌词…")
                            .font(.system(size: 12.5, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let lyrics, !lyrics.lines.isEmpty {
                    ScrollViewReader { proxy in
                        ScrollView(.vertical, showsIndicators: false) {
                            LazyVStack(alignment: .leading, spacing: 18) {
                                Color.clear.frame(height: 56)

                                ForEach(Array(lyrics.lines.enumerated()), id: \.element.id) { idx, line in
                                    let isActive = lyrics.isSynced && idx == activeIndex
                                    let distance = lyrics.isSynced ? abs(idx - activeIndex) : 1
                                    let isHovered = hoveredLineID == line.id

                                    Text(line.text)
                                        .font(.system(
                                            size: isActive ? 23.5 : 17.5,
                                            weight: isActive ? .bold : .medium,
                                            design: .rounded
                                        ))
                                        .foregroundStyle(lineColor(isActive: isActive, distance: distance, isHovered: isHovered))
                                        .lineSpacing(5)
                                        .multilineTextAlignment(.leading)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.vertical, isActive ? 3 : 0)
                                        .scaleEffect(isActive ? 1.0 : 0.96, anchor: .leading)
                                        .animation(.spring(response: 0.42, dampingFraction: 0.82), value: isActive)
                                        .contentShape(Rectangle())
                                        .onHover { hovering in
                                            hoveredLineID = hovering ? line.id : (hoveredLineID == line.id ? nil : hoveredLineID)
                                        }
                                        .onTapGesture {
                                            if lyrics.isSynced {
                                                onSeek(line.time)
                                            }
                                        }
                                        .id(line.id)
                                }

                                Color.clear.frame(height: 84)
                            }
                            .padding(.horizontal, 4)
                        }
                        .mask(
                            LinearGradient(
                                stops: [
                                    .init(color: .clear, location: 0.0),
                                    .init(color: .black, location: 0.14),
                                    .init(color: .black, location: 0.84),
                                    .init(color: .clear, location: 1.0)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .onChange(of: activeIndex) { _, newIdx in
                            guard lyrics.isSynced, lyrics.lines.indices.contains(newIdx) else { return }
                            withAnimation(.spring(response: 0.56, dampingFraction: 0.86)) {
                                proxy.scrollTo(lyrics.lines[newIdx].id, anchor: .center)
                            }
                        }
                        .onAppear {
                            if lyrics.isSynced, lyrics.lines.indices.contains(activeIndex) {
                                proxy.scrollTo(lyrics.lines[activeIndex].id, anchor: .center)
                            }
                        }
                    }
                } else {
                    // Graceful minimal empty fallback (never an ugly black box!)
                    VStack(spacing: 12) {
                        Text(isEnglish ? "No synced lyrics found" : "未自动匹配到同步歌词")
                            .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)

                        HStack(spacing: 8) {
                            LiquidGlassButton(size: .sm, style: .clear) {
                                manualQueryText = trackTitle
                                withAnimation(LiquidMotion.glassSwap) { isEditingQuery = true }
                            } label: {
                                Label(isEnglish ? "Search" : "手动匹配", systemImage: "magnifyingglass")
                                    .font(.system(size: 11.5, weight: .medium))
                            }

                            LiquidGlassButton(size: .sm, style: .clear) {
                                onSwitchToSleeve()
                            } label: {
                                Text(isEnglish ? "Sleeve" : "看封套")
                                    .font(.system(size: 11.5, weight: .medium))
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 256, maxHeight: 332)
        }
    }

    private func lineColor(isActive: Bool, distance: Int, isHovered: Bool) -> Color {
        if isActive {
            return .primary
        }
        if isHovered {
            return .primary.opacity(0.76)
        }
        switch distance {
        case 1: return .primary.opacity(colorScheme == .dark ? 0.44 : 0.42)
        case 2: return .primary.opacity(colorScheme == .dark ? 0.28 : 0.27)
        default: return .primary.opacity(colorScheme == .dark ? 0.18 : 0.17)
        }
    }

    private func submitManualQuery() {
        let q = manualQueryText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        withAnimation(LiquidMotion.glassSwap) { isEditingQuery = false }
        onManualSearch(q)
    }
}

/// Ultra-minimal floating glass toggle capsule: "封套 | 词" / "Sleeve | Lyrics"
struct StageModeSwitchPill: View {
    let isLyricsActive: Bool
    var isEnglish: Bool = false
    let onSelectSleeve: () -> Void
    let onSelectLyrics: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 2) {
            pillItem(isEnglish ? "Sleeve" : "封套", active: !isLyricsActive, action: onSelectSleeve)
            pillItem(isEnglish ? "Lyrics" : "词", active: isLyricsActive, action: onSelectLyrics)
        }
        .padding(2.5)
        .liquidGlassSurface(in: Capsule(), style: .clear, interactive: false, specularIntensity: 0.9)
    }

    private func pillItem(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10.5, weight: active ? .bold : .medium, design: .rounded))
                .foregroundStyle(active ? StudioTone.prominentForeground(for: colorScheme) : .secondary)
                .padding(.horizontal, 9)
                .frame(height: 21)
                .background {
                    if active {
                        Capsule()
                            .fill(StudioTone.prominentFill(for: colorScheme))
                    }
                }
        }
        .buttonStyle(.plain)
    }
}
