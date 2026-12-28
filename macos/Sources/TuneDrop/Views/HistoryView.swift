import SwiftUI

private enum HistoryFilterOption: String, CaseIterable, Identifiable, Hashable {
    case all = "全部"
    case mp3 = "MP3"
    case m4a = "M4A"
    case flac = "FLAC"
    case wav = "WAV"
    case m4r = "M4R"
    case mp4 = "MP4"

    var id: String { rawValue }

    var label: String {
        self == .all ? L10n.t("全部", "All") : rawValue
    }

    var mediaFormat: MediaFormat? {
        switch self {
        case .all: return nil
        case .mp3: return .mp3
        case .m4a: return .m4a
        case .flac: return .flac
        case .wav: return .wav
        case .m4r: return .m4r
        case .mp4: return .mp4
        }
    }

    static func from(_ format: MediaFormat?) -> HistoryFilterOption {
        switch format {
        case .none: return .all
        case .mp3: return .mp3
        case .m4a: return .m4a
        case .flac: return .flac
        case .wav: return .wav
        case .m4r: return .m4r
        case .mp4: return .mp4
        }
    }
}

struct HistoryView: View {
    @ObservedObject var vm: AppViewModel
    @ObservedObject var player: AudioPlayerService
    @State private var showClearConfirm = false
    @State private var hoveredItemID: UUID? = nil
    @Namespace private var searchDropletNS
    @Environment(\.colorScheme) private var colorScheme

    private static let dateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "MM-dd HH:mm"
        return df
    }()

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(vm.t("音乐库", "Music Library"))
                            .font(.system(size: 24, weight: .semibold, design: .rounded))
                            .tracking(-0.4)
                        Text(vm.t("已收藏 \(vm.history.count) 首曲目与片段，点击封面即可试听", "\(vm.history.count) track(s) collected · Click any cover to spin"))
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()

                    LiquidGlassButton(size: .sm, style: .prominent) {
                        vm.importLocalAudioFiles()
                    } label: {
                        Label(vm.t("导入本地音乐", "Import Music"), systemImage: "folder.badge.plus")
                    }

                    if !vm.history.isEmpty {
                        LiquidGlassButton(size: .sm, style: .clear) {
                            showClearConfirm = true
                        } label: {
                            Label(vm.t("清空记录", "Clear"), systemImage: "trash")
                        }
                    }
                }

                // Clean uniform 40px search + monochrome lens format filter
                HStack(spacing: 12) {
                    HStack(spacing: 8) {
                        HStack(spacing: 8) {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                            TextField(vm.t("搜索歌名、歌手或链接…", "Filter by title, artist, or format…"), text: $vm.historySearchText)
                                .textFieldStyle(.plain)
                                .font(.system(size: 13))
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 40)
                        .liquidGlassSurface(in: Capsule(), style: .regular, interactive: false, specularIntensity: 0.9)
                        .liquidGlassMorphID("libSearch", in: searchDropletNS)

                        if !vm.historySearchText.isEmpty {
                            LiquidGlassButton(size: .md, style: .clear, iconOnly: true) {
                                withAnimation(LiquidMotion.glassLens) {
                                    vm.historySearchText = ""
                                }
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            .liquidGlassMorphID("libClearDroplet", in: searchDropletNS)
                            .transition(.scale(scale: 0.45).combined(with: .opacity))
                        }
                    }
                    .liquidGlassContainer(spacing: 8)
                    .animation(LiquidMotion.glassLens, value: vm.historySearchText.isEmpty)

                    LiquidGlassTabs(
                        options: HistoryFilterOption.allCases,
                        selection: Binding(
                            get: { HistoryFilterOption.from(vm.historyFormatFilter) },
                            set: { vm.historyFormatFilter = $0.mediaFormat }
                        ),
                        height: 40
                    ) { opt, isSelected in
                        Text(opt.label)
                            .font(.system(size: 11.5, weight: isSelected ? .bold : .medium))
                            .foregroundStyle(isSelected ? StudioTone.prominentForeground(for: colorScheme) : .secondary)
                    }
                    .frame(width: 320)
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 12)
            .padding(.bottom, 14)
            .frame(maxWidth: .infinity)

            if vm.filteredHistory.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(vm.filteredHistory) { item in
                            historyRow(item)
                        }
                    }
                    .padding(.horizontal, 28)
                    .padding(.bottom, player.currentTrack != nil ? 112 : 28)
                    .frame(maxWidth: .infinity)
                }
                .scrollContentBackground(.hidden)
            }
        }
        .confirmationDialog(vm.t("确定清空音乐库记录吗？", "Clear all library records?"), isPresented: $showClearConfirm) {
            Button(vm.t("清空记录（不会删除已下载的本地文件）", "Clear History (keeps local audio files)"), role: .destructive) {
                vm.clearHistory()
            }
            Button(vm.t("取消", "Cancel"), role: .cancel) {}
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: vm.history.isEmpty ? "music.note.list" : "magnifyingglass")
                .font(.system(size: 36, weight: .ultraLight))
                .foregroundStyle(.secondary)
            Text(vm.history.isEmpty ? vm.t("音乐库还是空的", "Your Library is Empty") : vm.t("没有找到匹配曲目", "No Matching Tracks"))
                .font(.system(size: 15.5, weight: .semibold))
            Text(vm.history.isEmpty ? vm.t("下载完成的音乐和片段会自动收录在这里，也可导入或拖入本地音乐", "Exported tracks appear here, or import/drag local MP3 & FLAC files") : vm.t("试试换个关键词或筛选格式", "Try another keyword or format filter"))
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
            Spacer(minLength: 90)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func historyRow(_ item: HistoryItem) -> some View {
        let exists = item.fileExists
        let isPlaying = player.isPlayingFile(item.filePath)
        let isLoaded = player.isLoadedFile(item.filePath)
        let isHovered = hoveredItemID == item.id

        return LiquidGlassCard(cornerRadius: 18, padding: 12) {
            HStack(spacing: 14) {
                // Album artwork with hover / playing glass play overlay
                ZStack {
                    ArtworkView(urlString: item.thumbnailURL, localFilePath: item.filePath, width: 54, height: 54, cornerRadius: 12, shadowRadius: 6)

                    if exists && (isLoaded || isHovered) {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.black.opacity(0.36))
                            .frame(width: 54, height: 54)

                        if isPlaying && !isHovered {
                            AcousticEqualizerBars(
                                barCount: 3,
                                barWidth: 2.5,
                                maxHeight: 16,
                                spacing: 2.5,
                                isAnimating: true,
                                color: .white
                            )
                        } else {
                            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }
                }
                .onTapGesture {
                    if exists { vm.playHistoryItem(item) }
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 7) {
                        Text(item.title)
                            .font(.system(size: 14, weight: .semibold))
                            .lineLimit(1)
                        FormatBadge(format: item.format)
                        if let clip = item.clipRange {
                            LiquidGlassBadge(text: clip.displayRange)
                        }
                        if !exists {
                            LiquidGlassBadge(text: vm.t("已移出", "Missing"), tint: .red)
                        }
                    }

                    HStack(spacing: 8) {
                        if !item.uploader.isEmpty {
                            Text(item.uploader).lineLimit(1)
                        }
                        if let dur = item.durationSeconds, dur > 0 {
                            Text("· \(TimeFormatting.formatCompact(dur))")
                                .font(.system(size: 11.5, design: .monospaced))
                        }
                        Text("· \(TimeFormatting.formatFileSize(item.fileSizeBytes))")
                        Text("· \(Self.dateFormatter.string(from: item.downloadedAt))")
                    }
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                }

                Spacer()

                HStack(spacing: 8) {
                    LiquidGlassButton(
                        size: .sm,
                        style: isPlaying ? .prominent : .clear,
                        iconOnly: true,
                        isDisabled: !exists
                    ) {
                        vm.playHistoryItem(item)
                    } label: {
                        Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    }
                    .help(exists ? (isPlaying ? vm.t("暂停", "Pause") : vm.t("试听", "Play")) : vm.t("文件不存在", "File missing"))

                    LiquidGlassButtonGroup(height: 32) {
                        Button {
                            vm.revealInFinder(path: item.filePath)
                        } label: {
                            Image(systemName: "folder")
                                .font(.system(size: 12.5))
                                .frame(width: 28, height: 26)
                        }
                        .buttonStyle(.plain)
                        .disabled(!exists)
                        .opacity(exists ? 1 : 0.35)
                        .help(vm.t("在访达中显示", "Reveal in Finder"))

                        Divider().frame(height: 14).opacity(0.3)

                        Menu {
                            if !item.isLocalImport {
                                Button {
                                    vm.loadIntoComposer(url: item.sourceURL)
                                } label: {
                                    Label(vm.t("载入舞台重新剪辑", "Load in Trim Studio"), systemImage: "scissors")
                                }
                                Button {
                                    vm.redownloadHistoryItem(item)
                                } label: {
                                    Label(vm.t("重新下载", "Download Again"), systemImage: "arrow.clockwise")
                                }
                                Button {
                                    vm.copyToClipboard(item.sourceURL, label: vm.t("已复制原链接", "Source URL copied"))
                                } label: {
                                    Label(vm.t("复制链接", "Copy Source URL"), systemImage: "link")
                                }
                            }
                            if exists {
                                Button {
                                    vm.openFileExternally(path: item.filePath)
                                } label: {
                                    Label(vm.t("使用系统默认应用打开", "Open with Default App"), systemImage: "arrow.up.forward.app")
                                }
                            }
                            Divider()
                            Button(role: .destructive) {
                                vm.deleteHistoryItem(item)
                            } label: {
                                Label(vm.t("删除记录", "Remove from Library"), systemImage: "trash")
                            }
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(.system(size: 12.5))
                                .frame(width: 28, height: 26)
                        }
                        .menuStyle(.borderlessButton)
                        .frame(width: 28, height: 26)
                    }
                }
            }
        }
        .onHover { hovering in
            withAnimation(LiquidMotion.glassSwap) {
                hoveredItemID = hovering ? item.id : (hoveredItemID == item.id ? nil : hoveredItemID)
            }
        }
    }
}
