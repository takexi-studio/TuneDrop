import SwiftUI

/// Frameless Search Results Stage printed directly onto the brushed-aluminum right deck
/// below the transparent crystal VU meter:
/// - Source switcher pill (YouTube | B站)
/// - Thumbnail inline online stream preview (▶ / ❚❚ / spinner)
/// - Click row to load into Studio Trim & Export
/// - 1-click quick download button (↓ -> ✓)
struct SongSearchResultsView: View {
    let query: String
    let source: SearchSource
    let results: [SearchResultItem]
    let isSearching: Bool
    let errorMessage: String?
    let loadingPreviewID: String?
    let activePreviewURL: String?
    let isAudioPlaying: Bool
    let queuedURLs: Set<String>
    let currentFormatLabel: String
    var isEnglish: Bool = false
    let onSwitchSource: (SearchSource) -> Void
    let onPreviewItem: (SearchResultItem) -> Void
    let onSelectItem: (SearchResultItem) -> Void
    let onQuickDownload: (SearchResultItem) -> Void
    let onClose: () -> Void

    @State private var hoveredID: String? = nil
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 10) {
            // Compact frameless header: Back + Source Switcher (YouTube | B站) + count
            HStack(spacing: 8) {
                Button(action: onClose) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 26, height: 26)
                        .liquidGlassSurface(in: Circle(), style: .clear, interactive: true, specularIntensity: 0.8)
                }
                .buttonStyle(.plain)
                .help(isEnglish ? "Back to Sleeve Rack" : "返回唱片架")

                SearchSourceSwitchPill(selection: source, isEnglish: isEnglish, onSelect: onSwitchSource)

                Spacer()

                if !isSearching && !results.isEmpty {
                    Text(isEnglish ? "\(results.count) tracks" : "\(results.count) 首")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
            }

            // Results Body
            Group {
                if isSearching {
                    VStack(spacing: 14) {
                        StudioSpectrumVisualizer(accentColor: nil)
                            .frame(height: 86)
                        Text(isEnglish ? "Searching \(source.displayName) for \"\(query)\"…" : "正在 \(source.displayName) 搜索「\(query)」…")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let errorMessage, results.isEmpty {
                    VStack(spacing: 12) {
                        Text(errorMessage)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .lineLimit(3)

                        let otherSource: SearchSource = (source == .bilibili) ? .youtube : (source == .youtube ? .soundcloud : .bilibili)
                        HStack(spacing: 8) {
                            LiquidGlassButton(size: .sm, style: .clear) {
                                onSwitchSource(otherSource)
                            } label: {
                                Text(isEnglish ? "Try \(otherSource.displayName)" : "改用 \(otherSource.displayName) 搜索")
                                    .font(.system(size: 11.5, weight: .semibold))
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if results.isEmpty {
                    VStack(spacing: 10) {
                        Text(isEnglish ? "No results for \"\(query)\"" : "未找到「\(query)」的相关歌曲")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.secondary)
                        let otherSource: SearchSource = (source == .youtube) ? .bilibili : (source == .bilibili ? .soundcloud : .youtube)
                        LiquidGlassButton(size: .sm, style: .clear) {
                            onSwitchSource(otherSource)
                        } label: {
                            Text(isEnglish ? "Try \(otherSource.displayName)" : "试试 \(otherSource.displayName)")
                                .font(.system(size: 11.5, weight: .semibold))
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVStack(spacing: 5) {
                            ForEach(results) { item in
                                searchRow(item)
                            }
                            Color.clear.frame(height: 16)
                        }
                        .padding(.vertical, 4)
                    }
                    .mask(
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0.0),
                                .init(color: .black, location: 0.04),
                                .init(color: .black, location: 0.90),
                                .init(color: .clear, location: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
            }
            .frame(maxWidth: .infinity, minHeight: 256, maxHeight: 332)
        }
    }

    private func searchRow(_ item: SearchResultItem) -> some View {
        let isHovered = hoveredID == item.id
        let isLoadingThis = loadingPreviewID == item.id
        let isPreviewingThis = activePreviewURL == item.url
        let isPlayingThis = isPreviewingThis && isAudioPlaying
        let isQueued = queuedURLs.contains(item.url)

        return HStack(spacing: 10) {
            // Artwork Thumbnail with Inline Stream Preview Button (▶ / ❚❚ / spinner)
            Button {
                onPreviewItem(item)
            } label: {
                ZStack {
                    StudioArtworkImage(urlString: item.thumbnailURL) {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.primary.opacity(0.08))
                            .overlay(
                                Image(systemName: "music.note")
                                    .font(.system(size: 14))
                                    .foregroundStyle(.secondary)
                            )
                    }
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                    if isLoadingThis || isPlayingThis || isHovered || isPreviewingThis {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.black.opacity(isLoadingThis || isPlayingThis ? 0.52 : 0.36))
                            .frame(width: 44, height: 44)

                        if isLoadingThis {
                            ProgressView()
                                .controlSize(.small)
                                .tint(.white)
                        } else if isPlayingThis && !isHovered {
                            AcousticEqualizerBars(barCount: 3, barWidth: 2.5, maxHeight: 14, spacing: 2.5, isAnimating: true, color: .white)
                        } else {
                            Image(systemName: isPlayingThis ? "pause.fill" : "play.fill")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white)
                                .offset(x: isPlayingThis ? 0 : 1)
                        }
                    }
                }
            }
            .buttonStyle(.plain)
            .help(isPlayingThis ? (isEnglish ? "Pause Preview" : "暂停试听") : (isEnglish ? "Stream Preview" : "在线试听"))

            // Song Title + Uploader + Duration (Click loads into Studio Trim & Export)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    if !item.uploader.isEmpty {
                        Text(item.uploader)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    if let dur = item.duration, dur > 0 {
                        Text("·")
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                        Text(TimeFormatting.formatCompact(dur))
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture {
                onSelectItem(item)
            }

            // 1-Click Quick Download Button (↓ -> ✓)
            Button {
                onQuickDownload(item)
            } label: {
                Image(systemName: isQueued ? "checkmark" : "arrow.down")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(isQueued ? Color.green : StudioTone.prominentForeground(for: colorScheme))
                    .frame(width: 28, height: 28)
                    .background(
                        Circle()
                            .fill(
                                isQueued
                                    ? Color.green.opacity(0.16)
                                    : StudioTone.prominentFill(for: colorScheme).opacity(isHovered ? 1.0 : 0.85)
                            )
                    )
            }
            .buttonStyle(.plain)
            .help(isEnglish ? "Quick download as \(currentFormatLabel)" : "一键以 \(currentFormatLabel) 下载")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(
                    isPreviewingThis
                        ? Color.primary.opacity(colorScheme == .dark ? 0.11 : 0.075)
                        : (isHovered ? Color.primary.opacity(colorScheme == .dark ? 0.065 : 0.045) : Color.clear)
                )
        )
        .onHover { hovering in
            hoveredID = hovering ? item.id : (hoveredID == item.id ? nil : hoveredID)
        }
    }
}

private struct SearchSourceSwitchPill: View {
    let selection: SearchSource
    var isEnglish: Bool = false
    let onSelect: (SearchSource) -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 2) {
            ForEach(SearchSource.allCases) { src in
                let active = (selection == src)
                Button {
                    if !active { onSelect(src) }
                } label: {
                    Text(src.displayName)
                        .font(.system(size: 10.5, weight: active ? .bold : .medium, design: .rounded))
                        .foregroundStyle(active ? StudioTone.prominentForeground(for: colorScheme) : .secondary)
                        .padding(.horizontal, 9)
                        .frame(height: 22)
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
        .padding(2.5)
        .liquidGlassSurface(in: Capsule(), style: .clear, interactive: false, specularIntensity: 0.9)
    }
}
