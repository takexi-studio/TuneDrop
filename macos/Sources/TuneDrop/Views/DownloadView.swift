import SwiftUI

private enum PlaylistParseChoice: String, CaseIterable, Identifiable, Hashable {
    case single = "单曲"
    case playlist = "列表"
    var id: String { rawValue }
    var label: String {
        switch self {
        case .single: return L10n.t("单曲", "Single")
        case .playlist: return L10n.t("列表", "Playlist")
        }
    }
}

struct DownloadView: View {
    @ObservedObject var vm: AppViewModel
    @ObservedObject var player: AudioPlayerService
    var isDropHovering: Bool = false

    @State private var showOptionsPopover = false
    @State private var showCustomFilenameEditor = false
    @State private var lastAutoParsedURL: String = ""
    @State private var previewSpinActive = false

    @Namespace private var inputDropletNS
    @Namespace private var formatPillNS
    @Environment(\.colorScheme) private var colorScheme

    private var adaptiveAccent: Color? {
        vm.artworkPalette.first
    }

    private var isSingleStudioActive: Bool {
        !vm.isParsing && !vm.isBatchMode && vm.parsedMedia != nil && !(vm.parsedMedia?.isPlaylist ?? false)
    }

    private var currentTurntableMode: TurntableMode {
        if vm.isParsing || vm.isSearching { return .parsing }
        if let task = vm.activeStageTask {
            switch task.status {
            case .queued, .preparing, .downloading, .converting:
                return .downloading(progress: task.progress)
            case .completed:
                if let path = task.outputFilePath, player.isPlayingFile(path) { return .playing }
                return .completed
            case .failed, .cancelled:
                return .ready
            }
        }
        if isSingleStudioActive { return .ready }
        if player.isPlaying { return .playing }
        if previewSpinActive { return .playing }
        return .idle
    }

    private var currentVUState: VUMeterState {
        switch currentTurntableMode {
        case .idle: return .idle
        case .parsing: return .parsing
        case .ready, .completed: return .ready
        case .downloading(let p): return .downloading(progress: p)
        case .playing: return .playing
        }
    }

    private var activeVinylArtwork: String? {
        if let playing = player.currentTrack?.thumbnailURL, !playing.isEmpty { return playing }
        if let parsed = vm.parsedMedia?.thumbnailURL, !parsed.isEmpty { return parsed }
        return nil
    }

    private var peekingLeftSleeveArtwork: String? {
        activeVinylArtwork ?? vm.history.first?.thumbnailURL
    }

    private var liveTrackPosition: Double {
        if player.isPlaying || player.currentTrack != nil, player.duration > 0 {
            return min(max(player.currentTime / player.duration, 0.04), 0.96)
        }
        if let total = vm.parsedMedia?.duration, total > 1 {
            return min(max(vm.trimStartSeconds / total, 0.04), 0.96)
        }
        return 0.08
    }

    private var proxyShortPort: String {
        if let url = vm.systemProxySnapshot.preferredURL,
           let port = URL(string: url)?.port {
            return "\(port)"
        }
        return vm.settings.proxyMode == .disabled ? "OFF" : "DIRECT"
    }

    var body: some View {
        ZStack {
            if vm.isBatchMode {
                batchStage
            } else if let media = vm.parsedMedia, media.isPlaylist {
                playlistStage(media)
            } else {
                hybridCollectorConsole
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: vm.urlInput) { oldValue, newValue in
            let delta = newValue.count - oldValue.count
            guard delta > 12, !vm.isParsing else { return }
            let urls = YtDlpService.extractURLs(from: newValue)
            if urls.count == 1, urls[0] != lastAutoParsedURL, vm.parsedMedia?.originalURL != urls[0] {
                lastAutoParsedURL = urls[0]
                if YtDlpService.isPurePlaylistURL(urls[0]) {
                    vm.preferPlaylistParse = true
                } else if YtDlpService.hasVideoAndPlaylistParams(urls[0]) {
                    vm.preferPlaylistParse = false
                }
                vm.startParsingCurrentURL()
            }
        }
        .onChange(of: vm.parsedMedia?.id) { _, newID in
            if newID == nil { lastAutoParsedURL = "" }
            previewSpinActive = false
        }
    }

    // MARK: - Scheme C (Left Audiophile Turntable) + Scheme D (Right VU Meter + Vinyl Sleeve + Bare Baseline)

    private var hybridCollectorConsole: some View {
        GeometryReader { geo in
            let leftWidth = max(490, geo.size.width * 0.555)
            let bottomReserve: CGFloat = player.currentTrack != nil ? 92 : 20

            HStack(spacing: 0) {
                // LEFT 55.5%: Scheme C Monumental Technics S-Curved Tonearm Turntable + Peeking Crimson Sleeve
                TurntableView(
                    mode: currentTurntableMode,
                    artworkURLString: activeVinylArtwork,
                    embeddedArtwork: player.embeddedArtwork,
                    artworkFilePath: player.currentTrack?.filePath,
                    peekingSleeveURLString: peekingLeftSleeveArtwork,
                    peekingSleeveFilePath: player.currentTrack?.filePath ?? vm.history.first?.filePath,
                    trackPosition: liveTrackPosition,
                    accentColor: adaptiveAccent,
                    isDropHovering: isDropHovering,
                    diameter: 510
                ) {
                    handlePlatterTap()
                }
                .frame(width: leftWidth)
                .frame(maxHeight: .infinity)
                .padding(.bottom, bottomReserve * 0.35)

                // Hairline machined aluminum panel seam (Scheme D!)
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.black.opacity(colorScheme == .dark ? 0.35 : 0.10),
                                Color.black.opacity(colorScheme == .dark ? 0.35 : 0.11),
                                Color.black.opacity(colorScheme == .dark ? 0.25 : 0.08)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 1)
                    .overlay(
                        Rectangle()
                            .fill(Color.white.opacity(colorScheme == .dark ? 0.06 : 0.55))
                            .frame(width: 1)
                            .offset(x: 1)
                    )
                    .padding(.vertical, 4)

                // RIGHT 44.5%: Scheme D Collector's Right Panel
                rightSchemeDPanel
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, 30)
                    .padding(.top, 16)
                    .padding(.bottom, bottomReserve)
            }
        }
    }

    // MARK: - Scheme D Right Panel (URL Capsule -> Warm Curved-Glass Analog VU Meter -> Vinyl Sleeve / Studio -> Single Bare Baseline)

    private var rightSchemeDPanel: some View {
        VStack(spacing: 0) {
            // 1. Top Row: Slim URL Capsule (or compact back header when inspecting a parsed single track)
            if let media = vm.parsedMedia, !vm.isParsing {
                parsedTopBar(media: media)
            } else {
                slimURLSlot
            }

            if let error = vm.parseError, !vm.isParsing, vm.parsedMedia == nil {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.red).font(.system(size: 11.5))
                    Text(error).font(.system(size: 11.5)).lineLimit(2)
                    Spacer()
                    if error.contains("Cookie") || error.contains("代理") || error.contains("设置") || error.contains("Settings") || error.contains("Proxy") {
                        Button(vm.t("去设置", "Settings")) {
                            withAnimation(LiquidMotion.glassLens) { vm.selectedTab = .settings }
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.primary.opacity(0.10)))
                    }
                    Button { vm.parseError = nil } label: {
                        Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).foregroundStyle(.secondary)
                    }.buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .liquidGlassSurface(in: RoundedRectangle(cornerRadius: 14, style: .continuous), style: .clear, interactive: false)
                .padding(.top, 8)
            }

            // 2. Signature Transparent Smoked-Crystal Analog VU Meter (ALWAYS LIVE!)
            let compactVU = (vm.parsedMedia != nil && !vm.isParsing)
                || vm.isSearchActive
                || (player.currentTrack != nil && vm.showLyricsOnStage)
            AnalogVUMeterView(state: currentVUState, height: compactVU ? 86 : 112)
                .padding(.top, 16)
                .animation(LiquidMotion.glassLens, value: compactVU)

            Spacer(minLength: 10)

            // 3. Dynamic Center Stage: Live Spectrum (Parsing) / Trim & Export Studio (Ready) / Dual-Source Search Results / Scheme A Synced Lyrics (Playing) / Vinyl Sleeve Showcase (Idle)
            Group {
                if vm.isParsing {
                    parsingTelemetryBody
                } else if let media = vm.parsedMedia {
                    studioTrimAndExportBody(media: media)
                } else if vm.isSearchActive {
                    SongSearchResultsView(
                        query: vm.searchQuery,
                        source: vm.searchSource,
                        results: vm.searchResults,
                        isSearching: vm.isSearching,
                        errorMessage: vm.searchError,
                        loadingPreviewID: vm.loadingPreviewID,
                        activePreviewURL: player.currentTrack?.filePath,
                        isAudioPlaying: player.isPlaying,
                        queuedURLs: vm.quickDownloadedURLs,
                        currentFormatLabel: vm.selectedFormat.shortLabel,
                        isEnglish: vm.isEnglish,
                        onSwitchSource: { newSource in
                            vm.startSongSearch(query: vm.searchQuery, source: newSource)
                        },
                        onPreviewItem: { item in
                            vm.previewSearchItem(item)
                        },
                        onSelectItem: { item in
                            vm.selectSearchItemForStudio(item)
                        },
                        onQuickDownload: { item in
                            vm.quickDownloadSearchItem(item)
                        },
                        onClose: {
                            vm.closeSearchResults()
                        }
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
                } else if let track = player.currentTrack, vm.showLyricsOnStage {
                    VinylLyricsStageView(
                        trackTitle: track.title,
                        lyrics: vm.currentLyrics,
                        isLoading: vm.isLoadingLyrics,
                        currentTime: player.currentTime,
                        accentColor: adaptiveAccent,
                        isEnglish: vm.isEnglish,
                        onSeek: { sec in
                            player.seek(to: sec, endScrubbing: true)
                            if !player.isPlaying {
                                player.togglePlayPause()
                            }
                        },
                        onManualSearch: { query in
                            vm.searchLyricsManually(query: query)
                        },
                        onSwitchToSleeve: {
                            withAnimation(LiquidMotion.glassLens) {
                                vm.showLyricsOnStage = false
                            }
                        }
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
                } else {
                    VStack(spacing: 8) {
                        if player.currentTrack != nil {
                            HStack {
                                Spacer()
                                StageModeSwitchPill(
                                    isLyricsActive: false,
                                    isEnglish: vm.isEnglish,
                                    onSelectSleeve: {},
                                    onSelectLyrics: {
                                        withAnimation(LiquidMotion.glassLens) {
                                            vm.showLyricsOnStage = true
                                        }
                                    }
                                )
                            }
                        }

                        VinylSleeveRackView(
                            items: vm.history,
                            player: player,
                            sleeveSize: player.currentTrack != nil ? 186 : 214,
                            onSelectItem: { item in
                                if item.fileExists {
                                    vm.playHistoryItem(item)
                                } else {
                                    vm.loadIntoComposer(url: item.sourceURL)
                                }
                            },
                            onTapEmptySleeve: {
                                vm.pasteFromClipboard()
                            }
                        )
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
                }
            }
            .animation(.spring(response: 0.48, dampingFraction: 0.80), value: vm.isParsing)
            .animation(.spring(response: 0.48, dampingFraction: 0.80), value: vm.isSearchActive)
            .animation(.spring(response: 0.48, dampingFraction: 0.80), value: vm.parsedMedia?.id)
            .animation(.spring(response: 0.48, dampingFraction: 0.80), value: vm.showLyricsOnStage)

            Spacer(minLength: 10)

            // 4. Exact Scheme D Single-Line Bare-Deck Hardware Baseline
            schemeDBottomBaseline
        }
    }

    private var slimURLSlot: some View {
        let trimmedInput = vm.urlInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let isLinkMode = !vm.detectedURLs.isEmpty

        return HStack(spacing: 8) {
            HStack(spacing: 10) {
                TextField(vm.t("搜歌 / URL  ·  ⌘V", "Search song or URL  ·  ⌘V"), text: $vm.urlInput)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13.5, design: .rounded))
                    .padding(.leading, 8)
                    .onSubmit {
                        vm.submitComposerInput()
                    }

                if vm.isParsing || vm.isSearching {
                    LiquidGlassButton(size: .sm, style: .clear, iconOnly: true) {
                        if vm.isParsing { vm.cancelParsing() }
                        if vm.isSearching { vm.cancelSongSearch() }
                    } label: {
                        Image(systemName: "xmark").font(.system(size: 11.5, weight: .bold))
                    }
                    .help(vm.t("取消", "Cancel"))
                } else if trimmedInput.isEmpty {
                    LiquidGlassButton(size: .sm, style: .prominent, iconOnly: true) {
                        vm.pasteFromClipboard()
                    } label: {
                        Image(systemName: "doc.on.clipboard").font(.system(size: 12.5, weight: .semibold))
                    }
                    .help(vm.t("粘贴链接并解析", "Paste URL or Song Name"))
                } else {
                    LiquidGlassButton(size: .sm, style: .prominent, iconOnly: true) {
                        vm.submitComposerInput()
                    } label: {
                        Image(systemName: isLinkMode ? "arrow.right" : "magnifyingglass")
                            .font(.system(size: 12.5, weight: .bold))
                    }
                    .help(isLinkMode ? vm.t("落针解析", "Parse URL") : vm.t("搜歌", "Search"))
                }
            }
            .padding(.horizontal, 8)
            .frame(height: 44)
            .liquidGlassSurface(in: Capsule(), style: .regular, interactive: false, specularIntensity: 1.1)
            .shadow(color: .black.opacity(colorScheme == .dark ? 0.22 : 0.06), radius: 10, y: 4)
            .liquidGlassMorphID("schemeDSlot", in: inputDropletNS)

            if !trimmedInput.isEmpty && !vm.isParsing && !vm.isSearching {
                LiquidGlassButton(size: .md, style: .clear, iconOnly: true) {
                    vm.clearComposer()
                } label: {
                    Image(systemName: "xmark").font(.system(size: 11.5, weight: .semibold))
                }
                .liquidGlassMorphID("schemeDSlotClear", in: inputDropletNS)
                .transition(.scale(scale: 0.45).combined(with: .opacity))
            }
        }
        .liquidGlassContainer(spacing: 8)
        .animation(LiquidMotion.glassLens, value: trimmedInput.isEmpty)
    }

    private func parsedTopBar(media: MediaMetadata) -> some View {
        HStack(spacing: 8) {
            LiquidGlassButton(size: .sm, style: .clear, iconOnly: true) {
                vm.backFromParsedMedia()
            } label: {
                Image(systemName: "chevron.left").font(.system(size: 12, weight: .semibold))
            }
            .help(vm.isSearchActive ? vm.t("返回搜索结果", "Back to Search") : vm.t("返回唱片架", "Back to Sleeve Rack"))

            Spacer()

            if YtDlpService.hasVideoAndPlaylistParams(media.originalURL) {
                LiquidGlassTabs(
                    options: PlaylistParseChoice.allCases,
                    selection: Binding(
                        get: { vm.preferPlaylistParse ? .playlist : .single },
                        set: { newVal in
                            vm.preferPlaylistParse = (newVal == .playlist)
                            vm.startParsingCurrentURL()
                        }
                    ),
                    height: 32
                ) { choice, isSelected in
                    Text(choice.label)
                        .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? StudioTone.prominentForeground(for: colorScheme) : .secondary)
                }
                .frame(width: 124)
            }

            LiquidGlassBadge(text: media.extractor.uppercased())
        }
        .frame(height: 44)
    }

    // MARK: - Parsing Telemetry Body (Below the dancing Analog VU Meter)

    private var parsingTelemetryBody: some View {
        VStack(alignment: .leading, spacing: 18) {
            StudioSpectrumVisualizer(accentColor: adaptiveAccent)
                .frame(height: 110)

            HStack(spacing: 10) {
                if !vm.parsingURLHost.isEmpty {
                    LiquidGlassBadge(text: vm.parsingURLHost.uppercased())
                }
                BlurRiseText(
                    text: vm.parsingStatusText,
                    font: .system(size: 13.5, weight: .semibold, design: .rounded),
                    color: .primary
                )
                .frame(height: 22, alignment: .leading)
                Spacer()
            }
        }
        .transition(.opacity.combined(with: .scale(scale: 0.97)))
    }

    // MARK: - Studio Trim & Export Body (Below the Analog VU Meter when Parsed)

    private func studioTrimAndExportBody(media: MediaMetadata) -> some View {
        let stageTask = vm.activeStageTask

        return VStack(alignment: .leading, spacing: 16) {
            // Clean Editorial Track Title + Artist
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    if let dur = media.duration, dur > 0 {
                        Text(TimeFormatting.formatCompact(dur))
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                    if vm.isTrimmed {
                        let clipLen = Int(max(0, vm.trimEndSeconds - vm.trimStartSeconds).rounded())
                        LiquidGlassBadge(text: "\(clipLen)s", tint: adaptiveAccent)
                    }
                    Spacer()
                    if showCustomFilenameEditor {
                        HStack(spacing: 5) {
                            TextField("Filename", text: $vm.customFileName)
                                .textFieldStyle(.plain)
                                .font(.system(size: 11.5, design: .monospaced))
                                .padding(.horizontal, 8)
                                .frame(width: 136, height: 24)
                                .background(Capsule().fill(colorScheme == .dark ? Color.black.opacity(0.28) : Color.white.opacity(0.75)))
                                .onSubmit { showCustomFilenameEditor = false }
                            Button { showCustomFilenameEditor = false } label: {
                                Image(systemName: "checkmark").font(.system(size: 10.5, weight: .bold))
                            }.buttonStyle(.plain)
                        }
                    } else {
                        Button {
                            withAnimation(LiquidMotion.glassSwap) { showCustomFilenameEditor = true }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "pencil").font(.system(size: 10))
                                if !vm.customFileName.isEmpty {
                                    Text(vm.customFileName).font(.system(size: 11, design: .monospaced)).lineLimit(1)
                                }
                            }
                            .foregroundStyle(.tertiary)
                        }
                        .buttonStyle(.plain)
                        .help(vm.t("自定义文件名", "Custom filename"))
                    }
                }

                Text(media.title)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .tracking(-0.35)
                    .lineLimit(2)
                    .textSelection(.enabled)

                if !media.uploader.isEmpty {
                    Text(media.uploader)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            // Frameless Interactive Groove Trim Timeline (Sweeps the S-curved tonearm live!)
            VStack(alignment: .leading, spacing: 10) {
                if let total = media.duration, total > 1 {
                    RangeTrimSlider(
                        startSeconds: $vm.trimStartSeconds,
                        endSeconds: $vm.trimEndSeconds,
                        totalDuration: total,
                        accentColor: adaptiveAccent
                    ) {
                        vm.syncTrimTextsFromSeconds()
                    }
                } else {
                    Toggle(vm.t("片段截取", "Trim Clip"), isOn: $vm.enableTrim.animation(LiquidMotion.glassLens))
                        .font(.system(size: 12, weight: .medium))
                        .toggleStyle(LiquidGlassToggleStyle())
                }

                if vm.isTrimmed {
                    HStack(spacing: 8) {
                        timecodeNudgeGroup(
                            text: $vm.trimStartText,
                            onMinus: { vm.nudgeTrimStart(by: -1) },
                            onPlus: { vm.nudgeTrimStart(by: 1) }
                        )
                        Image(systemName: "arrow.right").font(.system(size: 9.5)).foregroundStyle(.tertiary)
                        timecodeNudgeGroup(
                            text: $vm.trimEndText,
                            onMinus: { vm.nudgeTrimEnd(by: -1) },
                            onPlus: { vm.nudgeTrimEnd(by: 1) }
                        )
                        Spacer()
                        LiquidGlassButton(size: .sm, style: .clear, iconOnly: true) {
                            vm.resetTrimToFull()
                        } label: {
                            Image(systemName: "arrow.counterclockwise").font(.system(size: 11))
                        }
                        .help(vm.t("还原整首", "Reset to full track"))
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }

            // Morphing Hero Export / Progress / Play Row
            HStack(spacing: 10) {
                if let task = stageTask, task.status.isActive || task.status == .queued {
                    HStack(spacing: 10) {
                        ProgressView().controlSize(.small)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(task.statusDetail).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                            if !task.speedText.isEmpty || !task.etaText.isEmpty {
                                Text([task.speedText, task.etaText].filter { !$0.isEmpty }.joined(separator: " · "))
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .liquidGlassSurface(in: Capsule(), style: .regular, interactive: false, specularIntensity: 1.0)

                    LiquidGlassButton(size: .md, style: .clear, iconOnly: true) {
                        vm.cancelTask(task.id)
                    } label: {
                        Image(systemName: "xmark").font(.system(size: 12, weight: .semibold))
                    }
                } else if let task = stageTask, task.status == .completed, let path = task.outputFilePath {
                    let isPlayingThis = player.isPlayingFile(path)
                    LiquidGlassButton(size: .lg, style: .prominent) {
                        vm.playTask(task)
                    } label: {
                        Label(isPlayingThis ? vm.t("暂停", "Pause") : vm.t("试听", "Play"), systemImage: isPlayingThis ? "pause.fill" : "play.fill")
                    }

                    LiquidGlassButtonGroup(height: 46) {
                        Button {
                            vm.revealInFinder(path: path)
                        } label: {
                            Image(systemName: "folder").font(.system(size: 14)).frame(width: 38, height: 38)
                        }
                        .buttonStyle(.plain)
                        .help(vm.t("在访达中显示", "Reveal in Finder"))

                        Divider().frame(height: 18).opacity(0.3)

                        Button {
                            withAnimation(LiquidMotion.glassLens) { vm.activeStageTaskID = nil }
                        } label: {
                            Image(systemName: "arrow.down.to.line").font(.system(size: 14)).frame(width: 38, height: 38)
                        }
                        .buttonStyle(.plain)
                        .help(vm.t("重新刻录其他格式", "Export in another format"))
                    }
                    Spacer()
                } else {
                    LiquidGlassActionButton(
                        title: primarySingleButtonTitle,
                        systemImage: "arrow.down",
                        accentColor: nil,
                        isDisabled: !vm.environmentInfo.isReady
                    ) {
                        vm.enqueueCurrentSelection()
                    }

                    if !vm.selectedFormat.isVideo {
                        Button {
                            withAnimation(LiquidMotion.glassSwap) {
                                vm.enableFadeInOut.toggle()
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "waveform.path")
                                    .font(.system(size: 10.5, weight: .semibold))
                                Text(vm.t("淡入淡出", "Fade"))
                                    .font(.system(size: 11, weight: vm.enableFadeInOut ? .bold : .medium, design: .rounded))
                            }
                            .foregroundStyle(vm.enableFadeInOut ? StudioTone.prominentForeground(for: colorScheme) : .secondary)
                            .padding(.horizontal, 11)
                            .frame(height: 32)
                            .background {
                                if vm.enableFadeInOut {
                                    Capsule().fill(StudioTone.prominentFill(for: colorScheme))
                                } else {
                                    Capsule().fill(Color.primary.opacity(colorScheme == .dark ? 0.07 : 0.05))
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .help(vm.t("导出音频开头与结尾自动平滑淡入淡出", "Apply 1.5s smooth fade in/out"))
                    }

                    Spacer()
                }
            }
            .animation(LiquidMotion.glassLens, value: stageTask?.status)

            if let task = stageTask, task.status == .failed, let err = task.errorMessage {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red).font(.system(size: 11.5))
                    Text(err).font(.system(size: 11)).lineLimit(2)
                    Spacer()
                    if err.contains("Cookie") || err.contains("代理") || err.contains("设置") || err.contains("更新引擎") || err.contains("Settings") || err.contains("Proxy") {
                        LiquidGlassButton(size: .sm, style: .clear) {
                            withAnimation(LiquidMotion.glassLens) { vm.selectedTab = .settings }
                        } label: { Text(vm.t("去设置", "Settings")) }
                    }
                    LiquidGlassButton(size: .sm, style: .prominent) { vm.retryTask(task.id) } label: { Text(vm.t("重试", "Retry")) }
                }
            }
        }
        .transition(.opacity.combined(with: .move(edge: .trailing)))
    }

    // MARK: - Exact Scheme D Single-Row Bare-Deck Bottom Baseline

    private var schemeDBottomBaseline: some View {
        HStack(spacing: 0) {
            // Compact bare-deck format switcher (MP3 active obsidian pill + clean bare labels)
            HStack(spacing: 1) {
                ForEach(MediaFormat.allCases) { fmt in
                    let isSelected = vm.selectedFormat == fmt
                    Button {
                        withAnimation(LiquidMotion.glassLens) {
                            vm.selectedFormat = fmt
                        }
                    } label: {
                        Text(fmt.shortLabel)
                            .font(.system(size: 10.5, weight: isSelected ? .bold : .semibold, design: .rounded))
                            .foregroundStyle(
                                isSelected
                                    ? StudioTone.prominentForeground(for: colorScheme)
                                    : Color.primary.opacity(0.55)
                            )
                            .padding(.horizontal, isSelected ? 8.5 : 5)
                            .frame(height: 24)
                            .background {
                                if isSelected {
                                    Capsule()
                                        .fill(StudioTone.prominentFill(for: colorScheme))
                                        .matchedGeometryEffect(id: "bareFormatPill", in: formatPillNS)
                                        .shadow(color: .black.opacity(0.18), radius: 4, y: 1.5)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }

            Spacer(minLength: 6)

            // Crisp single-line mono hardware readout: V0 · MUSIC · ● 1082
            HStack(spacing: 4.5) {
                Button {
                    showOptionsPopover.toggle()
                } label: {
                    Text(compactQualityCode)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .fixedSize()
                }
                .buttonStyle(.plain)
                .popover(isPresented: $showOptionsPopover, arrowEdge: .top) {
                    optionsPopoverContent
                }
                .help(vm.t("音质、封面与元数据设置", "Quality, artwork & metadata options"))

                Text("·").foregroundStyle(.quaternary)

                Button {
                    vm.chooseOutputFolder(updateDefault: false)
                } label: {
                    Text(URL(fileURLWithPath: vm.outputDirectoryPath).lastPathComponent.uppercased())
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .frame(maxWidth: 68)
                }
                .buttonStyle(.plain)
                .help(vm.t("保存位置：\(vm.outputDirectoryPath)", "Output folder: \(vm.outputDirectoryPath)"))

                Text("·").foregroundStyle(.quaternary)

                Button {
                    withAnimation(LiquidMotion.glassLens) { vm.selectedTab = .settings }
                } label: {
                    HStack(spacing: 3.5) {
                        Circle()
                            .fill(vm.systemProxySnapshot.preferredURL != nil ? Color.green : Color.secondary.opacity(0.45))
                            .frame(width: 5.5, height: 5.5)
                        Text(proxyShortPort)
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .fixedSize()
                    }
                }
                .buttonStyle(.plain)
                .help(vm.effectiveProxyDescription)
            }
        }
        .frame(height: 28)
    }

    private func handlePlatterTap() {
        if let task = vm.activeStageTask, task.status == .completed {
            vm.playTask(task)
        } else if player.currentTrack != nil {
            player.togglePlayPause()
        } else if !vm.isParsing && !isSingleStudioActive {
            withAnimation(LiquidMotion.glassLens) {
                previewSpinActive.toggle()
            }
        }
    }

    private func timecodeNudgeGroup(
        text: Binding<String>,
        onMinus: @escaping () -> Void,
        onPlus: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 2) {
            Button(action: onMinus) {
                Image(systemName: "minus").font(.system(size: 9.5, weight: .bold)).frame(width: 22, height: 26)
            }.buttonStyle(.plain)

            TextField("00:00:00", text: text)
                .textFieldStyle(.plain)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .multilineTextAlignment(.center)
                .frame(width: 68, height: 26)
                .onSubmit { vm.applyTrimTexts() }

            Button(action: onPlus) {
                Image(systemName: "plus").font(.system(size: 9.5, weight: .bold)).frame(width: 22, height: 26)
            }.buttonStyle(.plain)
        }
        .padding(.horizontal, 4)
        .background(Capsule().fill(colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.055)))
        .overlay(Capsule().strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.7), lineWidth: 0.8))
    }

    // MARK: - Playlist & Batch Stages

    private func playlistStage(_ media: MediaMetadata) -> some View {
        let selectedCount = media.playlistEntries.filter { $0.isSelected }.count

        return VStack(spacing: 16) {
            HStack(spacing: 10) {
                LiquidGlassButton(size: .sm, style: .clear, iconOnly: true) { vm.clearComposer() } label: {
                    Image(systemName: "chevron.left").font(.system(size: 12, weight: .semibold))
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(media.title).font(.system(size: 18, weight: .bold, design: .rounded)).lineLimit(1)
                    Text("\(selectedCount) / \(media.playlistEntries.count)")
                        .font(.system(size: 11.5, design: .monospaced)).foregroundStyle(.secondary)
                }
                Spacer()
                LiquidGlassButton(size: .sm, style: .clear) { vm.setAllPlaylistEntriesSelected(true) } label: { Text(vm.t("全选", "All")) }
                LiquidGlassButton(size: .sm, style: .clear) { vm.setAllPlaylistEntriesSelected(false) } label: { Text(vm.t("清空", "None")) }
            }

            LiquidGlassCard(cornerRadius: 22, padding: 12) {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(media.playlistEntries) { entry in
                            HStack(spacing: 12) {
                                Image(systemName: entry.isSelected ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 16))
                                    .foregroundStyle(entry.isSelected ? .primary : .tertiary)
                                Text("\(entry.index)").font(.system(size: 11.5, design: .monospaced)).foregroundStyle(.tertiary).frame(width: 26, alignment: .trailing)
                                ArtworkView(urlString: entry.thumbnailURL, width: 42, height: 30, cornerRadius: 6, shadowRadius: 3)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.title).font(.system(size: 13, weight: .medium)).lineLimit(1)
                                    if let uploader = entry.uploader, !uploader.isEmpty {
                                        Text(uploader).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                }
                                Spacer()
                                if let dur = entry.duration, dur > 0 {
                                    Text(TimeFormatting.formatCompact(dur)).font(.system(size: 11.5, design: .monospaced)).foregroundStyle(.secondary)
                                }
                            }
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 11).fill(entry.isSelected ? Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.055) : Color.clear))
                            .contentShape(Rectangle())
                            .onTapGesture { withAnimation(LiquidMotion.glassSwap) { vm.togglePlaylistEntry(entry.id) } }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }

            HStack(spacing: 12) {
                LiquidGlassTabs(options: MediaFormat.allCases, selection: $vm.selectedFormat, height: 44) { fmt, isSelected in
                    Text(fmt.shortLabel)
                        .font(.system(size: 12, weight: isSelected ? .bold : .medium, design: .rounded))
                        .foregroundStyle(isSelected ? StudioTone.prominentForeground(for: colorScheme) : .secondary)
                }
                .frame(width: 348)

                LiquidGlassButton(size: .md, style: .clear, iconOnly: true) { showOptionsPopover.toggle() } label: {
                    Image(systemName: "slider.horizontal.3")
                }
                .popover(isPresented: $showOptionsPopover, arrowEdge: .top) { optionsPopoverContent }

                Spacer()

                LiquidGlassActionButton(
                    title: vm.t("\(selectedCount) 首 · \(vm.selectedFormat.shortLabel)", "Export \(selectedCount) · \(vm.selectedFormat.shortLabel)"),
                    systemImage: "arrow.down",
                    isDisabled: selectedCount == 0 || !vm.environmentInfo.isReady
                ) { vm.enqueueCurrentSelection() }
            }
        }
        .padding(.horizontal, 28).padding(.top, 12)
        .padding(.bottom, player.currentTrack != nil ? 104 : 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var batchStage: some View {
        VStack(spacing: 16) {
            HStack {
                LiquidGlassButton(size: .sm, style: .clear, iconOnly: true) { vm.clearComposer() } label: {
                    Image(systemName: "chevron.left").font(.system(size: 12, weight: .semibold))
                }
                Text(vm.t("\(vm.detectedURLs.count) 条链接", "\(vm.detectedURLs.count) Links")).font(.system(size: 17, weight: .bold, design: .rounded))
                Spacer()
            }

            LiquidGlassCard(cornerRadius: 22, padding: 14) {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        ForEach(Array(vm.detectedURLs.enumerated()), id: \.offset) { idx, link in
                            HStack(spacing: 10) {
                                Text("\(idx + 1)").font(.system(size: 11.5, weight: .semibold, design: .monospaced)).foregroundStyle(.tertiary).frame(width: 24, alignment: .trailing)
                                Text(link).font(.system(size: 12, design: .monospaced)).lineLimit(1).truncationMode(.middle)
                                Spacer()
                            }
                            .padding(.horizontal, 10).padding(.vertical, 7)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(colorScheme == .dark ? 0.05 : 0.035)))
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }

            HStack(spacing: 12) {
                LiquidGlassTabs(options: MediaFormat.allCases, selection: $vm.selectedFormat, height: 44) { fmt, isSelected in
                    Text(fmt.shortLabel)
                        .font(.system(size: 12, weight: isSelected ? .bold : .medium, design: .rounded))
                        .foregroundStyle(isSelected ? StudioTone.prominentForeground(for: colorScheme) : .secondary)
                }
                .frame(width: 348)
                Spacer()
                LiquidGlassActionButton(
                    title: vm.t("全部下载（\(vm.detectedURLs.count)）", "Download All (\(vm.detectedURLs.count))"),
                    systemImage: "arrow.down",
                    isDisabled: !vm.environmentInfo.isReady
                ) { vm.enqueueCurrentSelection() }
            }
        }
        .padding(.horizontal, 28).padding(.top, 12)
        .padding(.bottom, player.currentTrack != nil ? 104 : 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Options Popover

    private var optionsPopoverContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(vm.t("输出参数", "Export Options")).font(.system(size: 13.5, weight: .semibold))

            if vm.selectedFormat.isVideo {
                Picker(vm.t("清晰度", "Resolution"), selection: $vm.selectedVideoQuality) {
                    ForEach(VideoQuality.allCases) { q in Text(q.displayName).tag(q) }
                }
            } else if vm.selectedFormat.supportsAudioBitrateChoice {
                Picker(vm.t("音质", "Bitrate"), selection: $vm.selectedAudioQuality) {
                    ForEach(AudioQuality.allCases) { q in Text(q.displayName).tag(q) }
                }
            }

            Divider()

            Toggle(vm.t("写入元数据", "Embed Metadata"), isOn: $vm.embedMetadata)
                .font(.system(size: 12.5))
                .toggleStyle(LiquidGlassToggleStyle())

            Toggle(
                vm.selectedFormat.supportsEmbeddedThumbnail
                    ? vm.t("嵌入封面", "Embed Artwork")
                    : vm.t("封面（当前格式不支持）", "Artwork (N/A for format)"),
                isOn: $vm.embedThumbnail
            )
            .font(.system(size: 12.5))
            .toggleStyle(LiquidGlassToggleStyle())
            .disabled(!vm.selectedFormat.supportsEmbeddedThumbnail)
            .opacity(vm.selectedFormat.supportsEmbeddedThumbnail ? 1 : 0.45)

            if !vm.selectedFormat.isVideo {
                Toggle(vm.t("同步导出 .lrc 歌词", "Save .lrc Lyrics"), isOn: $vm.saveLyricsFile)
                    .font(.system(size: 12.5))
                    .toggleStyle(LiquidGlassToggleStyle())

                Toggle(vm.t("音频淡入淡出", "Fade In / Out"), isOn: $vm.enableFadeInOut)
                    .font(.system(size: 12.5))
                    .toggleStyle(LiquidGlassToggleStyle())
            }

            Divider()

            HStack {
                Text(URL(fileURLWithPath: vm.outputDirectoryPath).lastPathComponent)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.secondary)
                Spacer()
                Button(vm.t("目录…", "Folder…")) {
                    showOptionsPopover = false
                    vm.chooseOutputFolder(updateDefault: false)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(16)
        .frame(width: 268)
    }

    private var compactQualityCode: String {
        if vm.selectedFormat.isVideo { return vm.selectedVideoQuality.rawValue.uppercased() }
        if vm.selectedFormat.isRingtone { return "40s" }
        if vm.selectedFormat.supportsAudioBitrateChoice {
            return vm.selectedAudioQuality == .bestV0 ? "V0" : vm.selectedAudioQuality.rawValue
        }
        return vm.t("无损", "HIRES")
    }

    private var primarySingleButtonTitle: String {
        if vm.isTrimmed {
            let start = TimeFormatting.parseTimecode(vm.trimStartText) ?? vm.trimStartSeconds
            let end = TimeFormatting.parseTimecode(vm.trimEndText) ?? vm.trimEndSeconds
            let dur = Int(max(0, end - start).rounded())
            return vm.t("截取 \(dur)s · \(vm.selectedFormat.shortLabel)", "Trim \(dur)s · \(vm.selectedFormat.shortLabel)")
        }
        return vm.t("导出 \(vm.selectedFormat.shortLabel)", "Export \(vm.selectedFormat.shortLabel)")
    }
}

/// 28-bar fluid 60fps Liquid Glass studio spectrum analyzer
struct StudioSpectrumVisualizer: View {
    var accentColor: Color? = nil
    @Environment(\.colorScheme) private var colorScheme
    private let barCount = 28

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            GeometryReader { geo in
                HStack(alignment: .center, spacing: 5) {
                    ForEach(0..<barCount, id: \.self) { idx in
                        let norm = Double(idx) / Double(barCount - 1)
                        let envelope = sin(norm * .pi)
                        let waveA = 0.5 + 0.5 * sin(t * 4.4 + Double(idx) * 0.45)
                        let waveB = 0.5 + 0.5 * cos(t * 2.8 - Double(idx) * 0.65)
                        let heightFrac = 0.14 + (0.86 * (waveA * 0.65 + waveB * 0.35) * (0.35 + 0.65 * envelope))
                        let h = max(8, geo.size.height * CGFloat(heightFrac))

                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        (accentColor ?? StudioTone.prominentFill(for: colorScheme)).opacity(0.95),
                                        (accentColor ?? StudioTone.prominentFill(for: colorScheme)).opacity(0.42)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(maxWidth: .infinity)
                            .frame(height: h)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}
