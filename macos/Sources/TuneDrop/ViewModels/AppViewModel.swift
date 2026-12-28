import Foundation
import SwiftUI
import AppKit
import AVFoundation
import UniformTypeIdentifiers

@MainActor
final class AppViewModel: ObservableObject {
    // MARK: - Navigation & Feedback
    @Published var selectedTab: SidebarTab = .download
    @Published var toastMessage: String?

    // MARK: - Dynamic Album-Artwork Ambient Palette (empty = achromatic pure glass)
    @Published var artworkPalette: [Color] = []

    // MARK: - Environment & Proxy
    @Published var environmentInfo: EnvironmentInfo = .empty
    @Published var isCheckingEnvironment: Bool = false
    @Published var systemProxySnapshot: SystemProxySnapshot = ProxyService.detectSystemProxy()
    @Published var isUpgradingYtDlp: Bool = false
    @Published var upgradeLog: String = ""

    // MARK: - Settings
    @Published var settings: AppSettings {
        didSet {
            L10n.setPreference(settings.language)
            PersistenceService.saveSettings(settings)
        }
    }

    var isEnglish: Bool {
        settings.language.isEnglish
    }

    func t(_ zh: String, _ en: String) -> String {
        isEnglish ? en : zh
    }

    // MARK: - Download Composer & Stage State
    @Published var urlInput: String = ""
    @Published var preferPlaylistParse: Bool = false
    @Published var isParsing: Bool = false
    @Published var parsingURLHost: String = ""
    @Published var parsingStatusText: String = L10n.t("正在握手媒体源…", "Connecting to media source…")
    @Published var parseError: String?
    @Published var parsedMedia: MediaMetadata?
    @Published var activeStageTaskID: UUID? = nil

    // MARK: - Smart Dual-Source Song Search & Stream Preview
    @Published var isSearchActive: Bool = false
    @Published var isSearching: Bool = false
    @Published var searchQuery: String = ""
    @Published var searchSource: SearchSource = .youtube
    @Published var searchResults: [SearchResultItem] = []
    @Published var searchError: String? = nil
    @Published var loadingPreviewID: String? = nil
    @Published var quickDownloadedURLs: Set<String> = []

    @Published var selectedFormat: MediaFormat
    @Published var selectedAudioQuality: AudioQuality
    @Published var selectedVideoQuality: VideoQuality
    @Published var embedMetadata: Bool
    @Published var embedThumbnail: Bool
    @Published var saveLyricsFile: Bool
    @Published var enableFadeInOut: Bool = false
    @Published var outputDirectoryPath: String
    @Published var customFileName: String = ""

    // Seamless trim state (dragging waveform thumbs activates trimming automatically)
    @Published var enableTrim: Bool = false
    @Published var trimStartSeconds: Double = 0
    @Published var trimEndSeconds: Double = 30
    @Published var trimStartText: String = "00:00:00"
    @Published var trimEndText: String = "00:00:30"

    // MARK: - Queue & Library (History)
    @Published var tasks: [DownloadTaskItem] = []
    @Published var history: [HistoryItem] = []
    @Published var historySearchText: String = ""
    @Published var historyFormatFilter: MediaFormat? = nil

    // MARK: - Built-in Audio Player & Synced Lyrics
    let player = AudioPlayerService()
    @Published var currentLyrics: TrackLyrics? = nil
    @Published var isLoadingLyrics: Bool = false
    @Published var showLyricsOnStage: Bool = false
    @Published var repeatMode: PlaybackRepeatMode = .sequence

    private var cancellationHandles: [UUID: ProcessCancellationHandle] = [:]
    private var parseTask: Task<Void, Never>?
    private var parseStageTicker: Task<Void, Never>?
    private var toastDismissTask: Task<Void, Never>?
    private var lyricsTask: Task<Void, Never>?
    private var searchTask: Task<Void, Never>?
    private var previewTask: Task<Void, Never>?

    init() {
        let saved = PersistenceService.loadSettings()
        L10n.setPreference(saved.language)
        self.settings = saved
        self.selectedFormat = saved.defaultFormat
        self.selectedAudioQuality = saved.defaultAudioQuality
        self.selectedVideoQuality = saved.defaultVideoQuality
        self.embedMetadata = saved.embedMetadata
        self.embedThumbnail = saved.embedThumbnail
        self.saveLyricsFile = saved.saveLyricsFile
        self.outputDirectoryPath = saved.outputDirectoryPath
        self.history = PersistenceService.loadHistory()

        self.player.onTrackEnded = { [weak self] in
            self?.handleTrackEnded()
        }

        Task {
            await refreshEnvironment()
        }
    }

    // MARK: - Computed Properties

    var detectedURLs: [String] {
        YtDlpService.extractURLs(from: urlInput)
    }

    var isBatchMode: Bool {
        detectedURLs.count > 1
    }

    var activeTaskCount: Int {
        tasks.filter { $0.status == .queued || $0.status.isActive }.count
    }

    var activeStageTask: DownloadTaskItem? {
        guard let id = activeStageTaskID else { return nil }
        return tasks.first { $0.id == id }
    }

    var activeArtworkURLString: String? {
        if let playing = player.currentTrack?.thumbnailURL, !playing.isEmpty {
            return playing
        }
        if selectedTab == .download, let parsed = parsedMedia?.thumbnailURL, !parsed.isEmpty {
            return parsed
        }
        return nil
    }

    var isTrimmed: Bool {
        guard let dur = parsedMedia?.duration, dur > 1 else {
            return enableTrim
        }
        return enableTrim || trimStartSeconds > 0.5 || trimEndSeconds < dur - 0.5
    }

    var filteredHistory: [HistoryItem] {
        history.filter { item in
            if let formatFilter = historyFormatFilter, item.format != formatFilter {
                return false
            }
            let query = historySearchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if query.isEmpty { return true }
            return item.title.lowercased().contains(query)
                || item.uploader.lowercased().contains(query)
                || item.sourceURL.lowercased().contains(query)
                || item.format.shortLabel.lowercased().contains(query)
        }
    }

    var effectiveProxyDescription: String {
        switch settings.proxyMode {
        case .autoSystem:
            if let url = systemProxySnapshot.preferredURL {
                return t("系统代理 \(url.replacingOccurrences(of: "http://", with: ""))", "Proxy \(url.replacingOccurrences(of: "http://", with: ""))")
            }
            return t("直连", "Direct")
        case .directWithFallback:
            if systemProxySnapshot.preferredURL != nil {
                return t("智能代理", "Smart Proxy")
            }
            return t("直连", "Direct")
        case .manual:
            let m = settings.manualProxyURL.trimmingCharacters(in: .whitespacesAndNewlines)
            return m.isEmpty ? t("代理未填", "No Proxy URL") : t("手动代理", "Manual Proxy")
        case .disabled:
            return t("强制直连", "Direct Only")
        }
    }

    // MARK: - Ambient Palette Synchronization

    func refreshAmbientPalette() {
        let targetURL = activeArtworkURLString
        guard let targetURL else {
            withAnimation(.easeInOut(duration: 0.9)) {
                artworkPalette = []
            }
            return
        }
        Task {
            let colors = await ArtworkPaletteService.shared.extractColors(from: targetURL)
            await MainActor.run {
                if self.activeArtworkURLString == targetURL {
                    withAnimation(.easeInOut(duration: 1.0)) {
                        self.artworkPalette = colors
                    }
                }
            }
        }
    }

    // MARK: - Toast

    func showToast(_ message: String) {
        toastDismissTask?.cancel()
        withAnimation(LiquidMotion.glassArrive) {
            toastMessage = message
        }
        toastDismissTask = Task {
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(LiquidMotion.glassSwap) {
                    self.toastMessage = nil
                }
            }
        }
    }

    // MARK: - Environment & Proxy

    func refreshEnvironment() async {
        isCheckingEnvironment = true
        systemProxySnapshot = ProxyService.detectSystemProxy()
        environmentInfo = await EnvironmentService.inspectEnvironment()
        isCheckingEnvironment = false
    }

    func refreshSystemProxy() {
        systemProxySnapshot = ProxyService.detectSystemProxy()
        showToast(t("代理状态已更新：\(systemProxySnapshot.summary)", "Proxy updated: \(systemProxySnapshot.summary)"))
    }

    func upgradeYtDlp() async {
        isUpgradingYtDlp = true
        upgradeLog = ""
        let proxy = ProxyService.resolvePrimaryProxy(mode: settings.proxyMode, manualURL: settings.manualProxyURL)
        let (ok, _) = await EnvironmentService.updateYtDlpStandalone(proxyURL: proxy) { [weak self] chunk in
            Task { @MainActor [weak self] in
                self?.upgradeLog += chunk
            }
        }
        isUpgradingYtDlp = false
        await refreshEnvironment()
        showToast(ok ? t("核心引擎 yt-dlp 已更新至最新版本", "Engine yt-dlp updated to the latest version") : t("更新未成功，请查看输出日志或开启代理重试", "Update failed — check log or network settings"))
    }

    // MARK: - Composer Helpers & Auto-Parse

    func pasteFromClipboard() {
        guard let str = NSPasteboard.general.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !str.isEmpty else {
            showToast(t("剪贴板里没有内容", "Clipboard is empty"))
            return
        }
        ingestRawLinkInput(str)
    }

    func ingestRawLinkInput(_ raw: String) {
        urlInput = raw
        parseError = nil
        activeStageTaskID = nil
        let urls = YtDlpService.extractURLs(from: raw)
        if urls.count == 1 {
            let single = urls[0]
            if YtDlpService.isPurePlaylistURL(single) {
                preferPlaylistParse = true
            } else if YtDlpService.hasVideoAndPlaylistParams(single) {
                preferPlaylistParse = false
            }
            startParsingCurrentURL()
        } else if urls.count > 1 {
            cancelParsing()
            parsedMedia = nil
            isSearchActive = false
            refreshAmbientPalette()
            showToast(t("已识别 \(urls.count) 条批量链接", "Detected \(urls.count) batch URLs"))
        } else {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                startSongSearch(query: trimmed, source: smartDefaultSearchSource)
            }
        }
    }

    func clearComposer() {
        cancelParsing()
        searchTask?.cancel()
        withAnimation(LiquidMotion.glassLens) {
            urlInput = ""
            parsedMedia = nil
            parseError = nil
            customFileName = ""
            activeStageTaskID = nil
            enableTrim = false
            trimStartSeconds = 0
            trimEndSeconds = 30
            syncTrimTextsFromSeconds()
            isSearchActive = false
            isSearching = false
            searchResults = []
            searchError = nil
        }
        refreshAmbientPalette()
    }

    // MARK: - Smart Dual-Source Song Search & Online Preview

    var smartDefaultSearchSource: SearchSource {
        if isEnglish { return .youtube }
        let hasProxy: Bool
        switch settings.proxyMode {
        case .manual:
            hasProxy = !settings.manualProxyURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .autoSystem, .directWithFallback:
            hasProxy = systemProxySnapshot.preferredURL != nil
        case .disabled:
            hasProxy = false
        }
        return hasProxy ? .youtube : .bilibili
    }

    func submitComposerInput() {
        let urls = detectedURLs
        if urls.count == 1 {
            isSearchActive = false
            startParsingCurrentURL()
        } else if urls.count > 1 {
            isSearchActive = false
            parsedMedia = nil
        } else {
            let trimmed = urlInput.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            startSongSearch(query: trimmed, source: isSearchActive ? searchSource : smartDefaultSearchSource)
        }
    }

    func startSongSearch(query: String, source: SearchSource) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        cancelParsing()
        searchTask?.cancel()

        withAnimation(LiquidMotion.glassLens) {
            selectedTab = .download
            parsedMedia = nil
            parseError = nil
            activeStageTaskID = nil
            isSearchActive = true
            isSearching = true
            searchQuery = trimmed
            searchSource = source
            searchError = nil
            searchResults = []
        }

        let currentSettings = settings
        let currentEnv = environmentInfo

        searchTask = Task { [weak self] in
            do {
                let items = try await SearchService.shared.search(
                    query: trimmed,
                    source: source,
                    limit: 8,
                    settings: currentSettings,
                    envInfo: currentEnv
                )
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    guard let self else { return }
                    withAnimation(LiquidMotion.glassLens) {
                        self.searchResults = items
                        self.isSearching = false
                    }
                }
            } catch {
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    guard let self else { return }
                    withAnimation(LiquidMotion.glassSwap) {
                        self.isSearching = false
                        self.searchError = error.localizedDescription
                    }
                }
            }
        }
    }

    func cancelSongSearch() {
        searchTask?.cancel()
        withAnimation(LiquidMotion.glassSwap) {
            isSearching = false
        }
    }

    func closeSearchResults() {
        searchTask?.cancel()
        withAnimation(LiquidMotion.glassLens) {
            isSearchActive = false
            isSearching = false
            searchResults = []
            searchError = nil
        }
    }

    func previewSearchItem(_ item: SearchResultItem) {
        if player.isLoadedFile(item.url) {
            player.togglePlayPause()
            return
        }

        previewTask?.cancel()
        loadingPreviewID = item.id
        let currentSettings = settings
        let currentEnv = environmentInfo

        previewTask = Task { [weak self] in
            do {
                let info = try await SearchService.shared.resolvePreviewStream(
                    url: item.url,
                    settings: currentSettings,
                    envInfo: currentEnv
                )
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    guard let self else { return }
                    self.loadingPreviewID = nil
                    let track = PlayingTrack(
                        filePath: item.url,
                        title: item.title,
                        subtitle: item.uploader.isEmpty ? item.source.displayName : item.uploader,
                        formatLabel: self.t("试听", "Preview"),
                        thumbnailURL: item.thumbnailURL
                    )
                    self.player.playRemoteStream(
                        streamURL: info.streamURL,
                        headers: info.headers,
                        track: track,
                        expectedDuration: info.duration ?? item.duration
                    )
                    self.refreshAmbientPalette()
                    self.loadLyrics(
                        filePath: item.url,
                        title: item.title,
                        artistHint: item.uploader,
                        duration: info.duration ?? item.duration
                    )
                }
            } catch {
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    guard let self else { return }
                    self.loadingPreviewID = nil
                    self.showToast(self.t("试听加载失败：\(error.localizedDescription)", "Preview failed: \(error.localizedDescription)"))
                }
            }
        }
    }

    func selectSearchItemForStudio(_ item: SearchResultItem) {
        let meta = MediaMetadata(
            id: item.id,
            originalURL: item.url,
            title: item.title,
            uploader: item.uploader,
            duration: item.duration,
            thumbnailURL: item.thumbnailURL,
            webpageURL: item.url,
            extractor: item.source.rawValue,
            isPlaylist: false,
            playlistEntries: []
        )
        withAnimation(LiquidMotion.glassLens) {
            parsedMedia = meta
            activeStageTaskID = nil
            customFileName = ""
            enableTrim = false
            trimStartSeconds = 0
            trimEndSeconds = max(1, item.duration ?? 30)
            syncTrimTextsFromSeconds()
        }
        refreshAmbientPalette()
    }

    func backFromParsedMedia() {
        withAnimation(LiquidMotion.glassLens) {
            parsedMedia = nil
            activeStageTaskID = nil
            customFileName = ""
            enableTrim = false
            if !isSearchActive {
                urlInput = ""
            }
        }
        refreshAmbientPalette()
    }

    func quickDownloadSearchItem(_ item: SearchResultItem) {
        guard environmentInfo.isReady else {
            showToast(t("请先检查 yt-dlp 与 ffmpeg 引擎状态", "Please check yt-dlp & ffmpeg engine status in Settings"))
            return
        }
        let req = DownloadRequest(
            url: item.url,
            titleHint: item.title,
            uploaderHint: item.uploader,
            thumbnailURL: item.thumbnailURL,
            durationHint: item.duration,
            format: selectedFormat,
            audioQuality: selectedAudioQuality,
            videoQuality: selectedVideoQuality,
            clipRange: nil,
            outputDirectoryPath: outputDirectoryPath,
            customFileName: nil,
            embedMetadata: embedMetadata,
            embedThumbnail: embedThumbnail,
            enableFadeInOut: enableFadeInOut,
            saveLyricsFile: saveLyricsFile
        )
        let task = DownloadTaskItem(request: req)
        tasks.insert(task, at: 0)
        quickDownloadedURLs.insert(item.url)
        showToast(t("已开始下载：\(item.title)", "Downloading: \(item.title)"))
        scheduleQueuedTasks()
    }

    // MARK: - Local Audio / Folder Import & Continuous Vinyl Playback

    nonisolated private static let supportedAudioExtensions: Set<String> = [
        "mp3", "m4a", "flac", "wav", "m4r", "aac", "ogg", "opus", "mp4"
    ]

    func importLocalAudioFiles() {
        let panel = NSOpenPanel()
        panel.title = t("导入本地音乐或文件夹", "Import Local Music or Folder")
        panel.prompt = t("导入到黑胶音乐库", "Import to Library")
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.audio, .mpeg4Movie, .folder]
        if panel.runModal() == .OK, !panel.urls.isEmpty {
            Task { await importFileURLs(panel.urls, autoPlaySingle: false) }
        }
    }

    nonisolated private static func collectAudioURLs(from urls: [URL]) -> [URL] {
        var audioURLs: [URL] = []
        let fm = FileManager.default
        for url in urls {
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { continue }
            if isDir.boolValue {
                if let enumerator = fm.enumerator(at: url, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
                    for case let fileURL as URL in enumerator {
                        if Self.supportedAudioExtensions.contains(fileURL.pathExtension.lowercased()) {
                            audioURLs.append(fileURL)
                        }
                    }
                }
            } else if Self.supportedAudioExtensions.contains(url.pathExtension.lowercased()) {
                audioURLs.append(url)
            }
        }
        return audioURLs
    }

    func importFileURLs(_ urls: [URL], autoPlaySingle: Bool) async {
        let audioURLs = Self.collectAudioURLs(from: urls)

        guard !audioURLs.isEmpty else {
            showToast(t("未找到可播放的音频文件（支持 MP3 / M4A / FLAC / WAV）", "No supported audio files found (MP3 / M4A / FLAC / WAV)"))
            return
        }

        let existingPaths = Set(history.map { $0.filePath })
        var importedItems: [HistoryItem] = []

        for fileURL in audioURLs.prefix(200) {
            if existingPaths.contains(fileURL.path) { continue }
            let ext = fileURL.pathExtension.lowercased()
            let fmt: MediaFormat = {
                switch ext {
                case "m4a", "aac": return .m4a
                case "flac": return .flac
                case "wav": return .wav
                case "m4r": return .m4r
                case "mp4": return .mp4
                default: return .mp3
                }
            }()

            let asset = AVURLAsset(url: fileURL)
            var title = fileURL.deletingPathExtension().lastPathComponent
            var artist = t("本地音乐", "Local Music")
            if let meta = try? await asset.load(.commonMetadata) {
                for item in meta {
                    if item.commonKey == .commonKeyTitle, let s = try? await item.load(.stringValue), !s.isEmpty {
                        title = s
                    } else if item.commonKey == .commonKeyArtist, let s = try? await item.load(.stringValue), !s.isEmpty {
                        artist = s
                    }
                }
            }
            let dur = (try? await asset.load(.duration).seconds).flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
            let size = EnvironmentService.fileSizeBytes(atPath: fileURL.path)

            importedItems.append(HistoryItem(
                id: UUID(),
                title: title,
                uploader: artist,
                sourceURL: "local://\(fileURL.path)",
                thumbnailURL: nil,
                filePath: fileURL.path,
                format: fmt,
                durationSeconds: dur,
                fileSizeBytes: size,
                clipRange: nil,
                downloadedAt: Date()
            ))
        }

        if !importedItems.isEmpty {
            history.insert(contentsOf: importedItems, at: 0)
            PersistenceService.saveHistory(history)
            showToast(t("已导入 \(importedItems.count) 首本地音乐到黑胶库", "Imported \(importedItems.count) local track(s) to Library"))
            if autoPlaySingle, let first = importedItems.first {
                selectedTab = .download
                playHistoryItem(first)
            }
        } else if autoPlaySingle, let firstPath = audioURLs.first?.path,
                  let existing = history.first(where: { $0.filePath == firstPath }) {
            selectedTab = .download
            playHistoryItem(existing)
        } else {
            showToast(t("所选音乐已在黑胶库中", "Selected music is already in your Library"))
        }
    }

    func cycleRepeatMode() {
        repeatMode = repeatMode.next
        showToast(t("播放模式：\(repeatMode.label)", "Playback: \(repeatMode.label)"))
    }

    func handleTrackEnded() {
        guard let current = player.currentTrack else { return }
        if repeatMode == .repeatOne {
            player.seek(to: 0, endScrubbing: true)
            player.togglePlayPause()
            return
        }
        let playable = history.filter { $0.fileExists }
        guard !playable.isEmpty else { return }
        if repeatMode == .shuffle {
            let candidates = playable.filter { $0.filePath != current.filePath }
            if let pick = (candidates.isEmpty ? playable : candidates).randomElement() {
                playHistoryItem(pick)
            }
            return
        }
        // Sequence loop across playable library
        if let idx = playable.firstIndex(where: { $0.filePath == current.filePath }) {
            let nextItem = playable[(idx + 1) % playable.count]
            playHistoryItem(nextItem)
        }
    }

    func playNextTrack() {
        let playable = history.filter { $0.fileExists }
        guard !playable.isEmpty else { return }
        if repeatMode == .shuffle, let currentPath = player.currentTrack?.filePath {
            let candidates = playable.filter { $0.filePath != currentPath }
            if let pick = (candidates.isEmpty ? playable : candidates).randomElement() {
                playHistoryItem(pick)
                return
            }
        }
        if let currentPath = player.currentTrack?.filePath,
           let idx = playable.firstIndex(where: { $0.filePath == currentPath }) {
            playHistoryItem(playable[(idx + 1) % playable.count])
        } else {
            playHistoryItem(playable[0])
        }
    }

    func playPreviousTrack() {
        let playable = history.filter { $0.fileExists }
        guard !playable.isEmpty else { return }
        if player.currentTime > 4.0 {
            player.seek(to: 0, endScrubbing: true)
            return
        }
        if let currentPath = player.currentTrack?.filePath,
           let idx = playable.firstIndex(where: { $0.filePath == currentPath }) {
            let prevIdx = (idx - 1 + playable.count) % playable.count
            playHistoryItem(playable[prevIdx])
        } else {
            playHistoryItem(playable[0])
        }
    }

    func chooseOutputFolder(updateDefault: Bool = false) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.prompt = t("选择保存目录", "Choose Folder")
        panel.directoryURL = URL(fileURLWithPath: updateDefault ? settings.outputDirectoryPath : outputDirectoryPath)

        if panel.runModal() == .OK, let url = panel.url {
            if updateDefault {
                settings.outputDirectoryPath = url.path
            }
            outputDirectoryPath = url.path
            showToast(t("保存目录已设为 \(url.lastPathComponent)", "Output folder set to \(url.lastPathComponent)"))
        }
    }

    func syncTrimTextsFromSeconds() {
        trimStartText = TimeFormatting.formatHMS(trimStartSeconds)
        trimEndText = TimeFormatting.formatHMS(trimEndSeconds)
        if let dur = parsedMedia?.duration, dur > 1 {
            enableTrim = trimStartSeconds > 0.5 || trimEndSeconds < dur - 0.5
        }
    }

    func resetTrimToFull() {
        withAnimation(LiquidMotion.glassLens) {
            enableTrim = false
            trimStartSeconds = 0
            trimEndSeconds = parsedMedia?.duration ?? 30
            trimStartText = TimeFormatting.formatHMS(trimStartSeconds)
            trimEndText = TimeFormatting.formatHMS(trimEndSeconds)
        }
    }

    func applyTrimTexts() {
        let maxDur = parsedMedia?.duration ?? 86_400
        if let s = TimeFormatting.parseTimecode(trimStartText) {
            trimStartSeconds = max(0, min(s, maxDur))
        }
        if let e = TimeFormatting.parseTimecode(trimEndText) {
            trimEndSeconds = max(0, min(e, maxDur))
        }
        if trimEndSeconds <= trimStartSeconds {
            trimEndSeconds = min(maxDur, trimStartSeconds + 5)
        }
        syncTrimTextsFromSeconds()
    }

    func nudgeTrimStart(by delta: Double) {
        let maxEnd = max(0, trimEndSeconds - 1)
        trimStartSeconds = max(0, min(maxEnd, trimStartSeconds + delta))
        syncTrimTextsFromSeconds()
    }

    func nudgeTrimEnd(by delta: Double) {
        let maxDur = parsedMedia?.duration ?? 86_400
        trimEndSeconds = max(trimStartSeconds + 1, min(maxDur, trimEndSeconds + delta))
        syncTrimTextsFromSeconds()
    }

    func togglePlaylistEntry(_ entryID: String) {
        guard var media = parsedMedia else { return }
        if let idx = media.playlistEntries.firstIndex(where: { $0.id == entryID }) {
            media.playlistEntries[idx].isSelected.toggle()
            parsedMedia = media
        }
    }

    func setAllPlaylistEntriesSelected(_ selected: Bool) {
        guard var media = parsedMedia else { return }
        for idx in media.playlistEntries.indices {
            media.playlistEntries[idx].isSelected = selected
        }
        parsedMedia = media
    }

    // MARK: - Choreographed URL Parsing

    func startParsingCurrentURL() {
        parseTask?.cancel()
        parseTask = Task {
            await parseCurrentURL()
        }
    }

    func cancelParsing() {
        parseTask?.cancel()
        parseTask = nil
        parseStageTicker?.cancel()
        parseStageTicker = nil
        if isParsing {
            withAnimation(LiquidMotion.glassLens) {
                isParsing = false
            }
        }
    }

    func parseCurrentURL() async {
        let urls = detectedURLs
        guard let firstURL = urls.first else {
            parseError = t("请输入有效的 http:// 或 https:// 链接。", "Please enter a valid http:// or https:// URL.")
            return
        }
        guard urls.count == 1 else {
            parsedMedia = nil
            parseError = nil
            return
        }

        systemProxySnapshot = ProxyService.detectSystemProxy()
        let host = URL(string: firstURL)?.host?.replacingOccurrences(of: "www.", with: "") ?? t("媒体源", "source")

        withAnimation(LiquidMotion.glassLens) {
            isParsing = true
            parseError = nil
            parsedMedia = nil
            activeStageTaskID = nil
            parsingURLHost = host
            parsingStatusText = systemProxySnapshot.preferredURL != nil && settings.proxyMode == .autoSystem
                ? t("正在经由系统代理握手 \(host)…", "Connecting to \(host) via proxy…")
                : t("正在连接 \(host)…", "Connecting to \(host)…")
        }

        // Launch choreographed parsing narrative stages
        parseStageTicker?.cancel()
        let stages = [
            systemProxySnapshot.preferredURL != nil && settings.proxyMode == .autoSystem
                ? t("正在落针经由代理握手 \(host)…", "Dropping needle via proxy on \(host)…")
                : t("正在落针连接 \(host)…", "Dropping needle on \(host)…"),
            t("唱针扫轨中 · 探测无损音轨与码率…", "Scanning grooves · Detecting audio streams…"),
            t("正在冲压高清专辑封面与氛围光场…", "Loading album artwork & ambient tone…"),
            t("即将展开黑胶剪辑控制台…", "Preparing vinyl studio console…")
        ]
        parseStageTicker = Task { [weak self] in
            for idx in 1..<stages.count {
                try? await Task.sleep(nanoseconds: 1_550_000_000)
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    guard let self, self.isParsing else { return }
                    self.parsingStatusText = stages[idx]
                }
            }
        }

        let allowPlaylist = YtDlpService.isPurePlaylistURL(firstURL) || preferPlaylistParse

        do {
            let metadata = try await YtDlpService.fetchMetadata(
                url: firstURL,
                allowPlaylist: allowPlaylist,
                settings: settings,
                envInfo: environmentInfo
            )
            guard !Task.isCancelled else { return }
            parseStageTicker?.cancel()

            // Pre-extract album artwork dominant colors right as card unfolds
            let palette = await ArtworkPaletteService.shared.extractColors(from: metadata.thumbnailURL)
            guard !Task.isCancelled else { return }

            withAnimation(LiquidMotion.glassUnfold) {
                parsedMedia = metadata
                isParsing = false
                artworkPalette = palette
                enableTrim = false
                if let dur = metadata.duration, dur > 0 {
                    trimStartSeconds = 0
                    trimEndSeconds = dur
                } else {
                    trimStartSeconds = 0
                    trimEndSeconds = 30
                }
                trimStartText = TimeFormatting.formatHMS(trimStartSeconds)
                trimEndText = TimeFormatting.formatHMS(trimEndSeconds)
            }
        } catch {
            guard !Task.isCancelled else { return }
            parseStageTicker?.cancel()
            withAnimation(LiquidMotion.glassLens) {
                parsedMedia = nil
                isParsing = false
                parseError = error.localizedDescription
            }
        }
    }

    // MARK: - Enqueue Downloads

    func enqueueCurrentSelection() {
        let urls = detectedURLs
        guard parsedMedia != nil || !urls.isEmpty else {
            parseError = t("请先搜歌或粘贴至少一条音乐/视频链接。", "Search a song or paste at least one media URL first.")
            return
        }
        guard environmentInfo.isReady else {
            parseError = t("未检测到 yt-dlp 或 ffmpeg，请先在「设置」中检查核心引擎。", "Engine yt-dlp or ffmpeg missing — please check Settings.")
            return
        }

        if isTrimmed {
            applyTrimTexts()
        }

        var createdTasks: [DownloadTaskItem] = []

        if urls.count > 1 && parsedMedia == nil {
            for url in urls {
                let req = DownloadRequest(
                    url: url,
                    titleHint: nil,
                    uploaderHint: nil,
                    thumbnailURL: nil,
                    durationHint: nil,
                    format: selectedFormat,
                    audioQuality: selectedAudioQuality,
                    videoQuality: selectedVideoQuality,
                    clipRange: nil,
                    outputDirectoryPath: outputDirectoryPath,
                    customFileName: nil,
                    embedMetadata: embedMetadata,
                    embedThumbnail: embedThumbnail,
                    enableFadeInOut: enableFadeInOut,
                    saveLyricsFile: saveLyricsFile
                )
                createdTasks.append(DownloadTaskItem(request: req))
            }
            tasks.insert(contentsOf: createdTasks, at: 0)
            withAnimation(LiquidMotion.glassLens) {
                selectedTab = .queue
            }
            showToast(t("已将 \(createdTasks.count) 条链接加入下载队列", "Added \(createdTasks.count) links to queue"))
        } else if let media = parsedMedia, media.isPlaylist {
            let selectedEntries = media.playlistEntries.filter { $0.isSelected }
            guard !selectedEntries.isEmpty else {
                showToast(t("请至少勾选 1 首播放列表曲目", "Please select at least 1 track"))
                return
            }
            for entry in selectedEntries {
                let req = DownloadRequest(
                    url: entry.url,
                    titleHint: entry.title,
                    uploaderHint: entry.uploader ?? media.uploader,
                    thumbnailURL: entry.thumbnailURL ?? media.thumbnailURL,
                    durationHint: entry.duration,
                    format: selectedFormat,
                    audioQuality: selectedAudioQuality,
                    videoQuality: selectedVideoQuality,
                    clipRange: nil,
                    outputDirectoryPath: outputDirectoryPath,
                    customFileName: nil,
                    embedMetadata: embedMetadata,
                    embedThumbnail: embedThumbnail,
                    enableFadeInOut: enableFadeInOut,
                    saveLyricsFile: saveLyricsFile
                )
                createdTasks.append(DownloadTaskItem(request: req))
            }
            tasks.insert(contentsOf: createdTasks, at: 0)
            withAnimation(LiquidMotion.glassLens) {
                selectedTab = .queue
            }
            showToast(t("已添加 \(createdTasks.count) 首曲目到队列", "Added \(createdTasks.count) track(s) to queue"))
        } else {
            // Single track: stay right on the Studio Stage with live morphing progress & completion!
            let clip: ClipRange?
            if isTrimmed {
                guard trimEndSeconds > trimStartSeconds + 0.2 else {
                    parseError = t("结束时间必须大于开始时间。", "End time must be greater than start time.")
                    return
                }
                clip = ClipRange(startSeconds: trimStartSeconds, endSeconds: trimEndSeconds)
            } else {
                clip = nil
            }

            let targetURL = parsedMedia?.webpageURL ?? urls[0]
            let trimmedCustomName = customFileName.trimmingCharacters(in: .whitespacesAndNewlines)

            let req = DownloadRequest(
                url: targetURL,
                titleHint: parsedMedia?.title,
                uploaderHint: parsedMedia?.uploader,
                thumbnailURL: parsedMedia?.thumbnailURL,
                durationHint: parsedMedia?.duration,
                format: selectedFormat,
                audioQuality: selectedAudioQuality,
                videoQuality: selectedVideoQuality,
                clipRange: clip,
                outputDirectoryPath: outputDirectoryPath,
                customFileName: trimmedCustomName.isEmpty ? nil : trimmedCustomName,
                embedMetadata: embedMetadata,
                embedThumbnail: embedThumbnail,
                enableFadeInOut: enableFadeInOut,
                saveLyricsFile: saveLyricsFile
            )
            let newTask = DownloadTaskItem(request: req)
            tasks.insert(newTask, at: 0)
            withAnimation(LiquidMotion.glassLens) {
                activeStageTaskID = newTask.id
            }
        }

        scheduleQueuedTasks()
    }

    // MARK: - Queue Scheduler

    func scheduleQueuedTasks() {
        let runningCount = tasks.filter { $0.status.isActive }.count
        let slotsAvailable = max(0, settings.maxConcurrentDownloads - runningCount)
        guard slotsAvailable > 0 else { return }

        let queuedIDs = tasks.reversed().filter { $0.status == .queued }.prefix(slotsAvailable).map { $0.id }
        for id in queuedIDs {
            startTask(id: id)
        }
    }

    private func startTask(id: UUID) {
        guard let idx = tasks.firstIndex(where: { $0.id == id }) else { return }
        let request = tasks[idx].request
        tasks[idx].status = .preparing
        tasks[idx].progress = 0.03
        tasks[idx].errorMessage = nil
        tasks[idx].statusDetail = t("准备音频流…", "Preparing audio stream…")

        let handle = ProcessCancellationHandle()
        cancellationHandles[id] = handle
        let currentSettings = settings
        let currentEnv = environmentInfo

        Task { [weak self] in
            guard let self else { return }
            do {
                let result = try await YtDlpService.download(
                    request: request,
                    settings: currentSettings,
                    envInfo: currentEnv,
                    cancellationHandle: handle
                ) { [weak self] update in
                    Task { @MainActor [weak self] in
                        self?.applyProgressUpdate(update, to: id)
                    }
                }

                let filePath = result.outputFilePath
                let probedDuration = await EnvironmentService.probeDurationSeconds(
                    filePath: filePath,
                    ffprobePath: currentEnv.ffprobe.path
                )
                let fileSize = EnvironmentService.fileSizeBytes(atPath: filePath)

                // Optionally export sidecar .lrc synced lyrics next to audio file (for car USB / phone players!)
                if request.saveLyricsFile && !request.format.isVideo && !request.format.isRingtone {
                    let lrcTitle = request.titleHint ?? URL(fileURLWithPath: filePath).deletingPathExtension().lastPathComponent
                    _ = await LyricsService.shared.exportSidecarLRC(
                        forAudioPath: filePath,
                        title: lrcTitle,
                        artistHint: request.uploaderHint ?? "",
                        duration: probedDuration ?? request.durationHint
                    )
                }

                await MainActor.run {
                    self.cancellationHandles.removeValue(forKey: id)
                    if let doneIdx = self.tasks.firstIndex(where: { $0.id == id }) {
                        let fileNameNoExt = URL(fileURLWithPath: filePath).deletingPathExtension().lastPathComponent
                        if self.tasks[doneIdx].title == self.tasks[doneIdx].request.url {
                            self.tasks[doneIdx].title = fileNameNoExt
                        }
                        withAnimation(LiquidMotion.glassLens) {
                            self.tasks[doneIdx].status = .completed
                            self.tasks[doneIdx].progress = 1.0
                            self.tasks[doneIdx].statusDetail = self.t("已完成 · \(TimeFormatting.formatFileSize(fileSize))", "Done · \(TimeFormatting.formatFileSize(fileSize))")
                            self.tasks[doneIdx].speedText = ""
                            self.tasks[doneIdx].etaText = ""
                            self.tasks[doneIdx].outputFilePath = filePath
                            self.tasks[doneIdx].usedProxy = result.usedProxy
                            self.tasks[doneIdx].completedAt = Date()
                        }

                        let historyEntry = HistoryItem(
                            id: UUID(),
                            title: self.tasks[doneIdx].title,
                            uploader: self.tasks[doneIdx].uploader,
                            sourceURL: request.url,
                            thumbnailURL: self.tasks[doneIdx].thumbnailURL,
                            filePath: filePath,
                            format: request.format,
                            durationSeconds: probedDuration ?? request.clipRange?.duration ?? request.durationHint,
                            fileSizeBytes: fileSize,
                            clipRange: request.clipRange,
                            downloadedAt: Date()
                        )
                        self.appendHistory(historyEntry)
                    }
                    self.scheduleQueuedTasks()
                }
            } catch {
                await MainActor.run {
                    self.cancellationHandles.removeValue(forKey: id)
                    if let failIdx = self.tasks.firstIndex(where: { $0.id == id }) {
                        withAnimation(LiquidMotion.glassLens) {
                            if handle.isCancelled {
                                self.tasks[failIdx].status = .cancelled
                                self.tasks[failIdx].statusDetail = self.t("已取消", "Cancelled")
                                self.tasks[failIdx].errorMessage = nil
                            } else {
                                self.tasks[failIdx].status = .failed
                                self.tasks[failIdx].statusDetail = self.t("下载失败", "Download Failed")
                                self.tasks[failIdx].errorMessage = error.localizedDescription
                            }
                            self.tasks[failIdx].speedText = ""
                            self.tasks[failIdx].etaText = ""
                        }
                    }
                    self.scheduleQueuedTasks()
                }
            }
        }
    }

    private func applyProgressUpdate(_ update: DownloadProgressUpdate, to taskID: UUID) {
        guard let idx = tasks.firstIndex(where: { $0.id == taskID }) else { return }
        if let status = update.status {
            tasks[idx].status = status
        }
        if let progress = update.progress {
            tasks[idx].progress = max(tasks[idx].progress, min(progress, 0.99))
        }
        if let detail = update.statusDetail {
            tasks[idx].statusDetail = detail
        }
        if let speed = update.speedText {
            tasks[idx].speedText = speed
        }
        if let eta = update.etaText {
            tasks[idx].etaText = eta
        }
        if let proxy = update.usedProxy {
            tasks[idx].usedProxy = proxy
        }
        if let logLine = update.logLine {
            tasks[idx].logLines.append(logLine)
            if tasks[idx].logLines.count > 120 {
                tasks[idx].logLines.removeFirst(tasks[idx].logLines.count - 120)
            }
        }
    }

    func cancelTask(_ id: UUID) {
        if let handle = cancellationHandles[id] {
            handle.cancel()
        } else if let idx = tasks.firstIndex(where: { $0.id == id }), tasks[idx].status == .queued {
            tasks[idx].status = .cancelled
            tasks[idx].statusDetail = t("已取消", "Cancelled")
        }
    }

    func retryTask(_ id: UUID) {
        guard let idx = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[idx].status = .queued
        tasks[idx].progress = 0
        tasks[idx].errorMessage = nil
        tasks[idx].statusDetail = t("等待重试…", "Retrying…")
        tasks[idx].logLines.append("[TuneDrop] \(t("重新加入队列", "Re-queued"))")
        scheduleQueuedTasks()
    }

    func removeTask(_ id: UUID) {
        cancelTask(id)
        if activeStageTaskID == id {
            activeStageTaskID = nil
        }
        tasks.removeAll { $0.id == id }
    }

    func clearFinishedTasks() {
        tasks.removeAll { $0.status.isFinished }
    }

    func cancelAllRunningTasks() {
        cancelParsing()
        for handle in cancellationHandles.values {
            handle.cancel()
        }
        cancellationHandles.removeAll()
    }

    // MARK: - Library / History Actions

    private func appendHistory(_ item: HistoryItem) {
        history.insert(item, at: 0)
        if history.count > 500 {
            history = Array(history.prefix(500))
        }
        PersistenceService.saveHistory(history)
    }

    func deleteHistoryItem(_ item: HistoryItem) {
        history.removeAll { $0.id == item.id }
        PersistenceService.saveHistory(history)
    }

    func clearHistory() {
        history.removeAll()
        PersistenceService.saveHistory(history)
        showToast(t("已清空音乐库记录", "Library history cleared"))
    }

    func redownloadHistoryItem(_ item: HistoryItem) {
        let req = DownloadRequest(
            url: item.sourceURL,
            titleHint: item.title,
            uploaderHint: item.uploader,
            thumbnailURL: item.thumbnailURL,
            durationHint: item.durationSeconds,
            format: item.format,
            audioQuality: settings.defaultAudioQuality,
            videoQuality: settings.defaultVideoQuality,
            clipRange: item.clipRange,
            outputDirectoryPath: settings.outputDirectoryPath,
            customFileName: nil,
            embedMetadata: settings.embedMetadata,
            embedThumbnail: settings.embedThumbnail
        )
        tasks.insert(DownloadTaskItem(request: req), at: 0)
        selectedTab = .queue
        showToast(t("已重新加入队列", "Added back to queue"))
        scheduleQueuedTasks()
    }

    func loadIntoComposer(url: String) {
        selectedTab = .download
        ingestRawLinkInput(url)
    }

    // MARK: - Playback & Finder Integration

    func playTask(_ task: DownloadTaskItem) {
        guard let path = task.outputFilePath else { return }
        let wasSame = player.isLoadedFile(path)
        let track = PlayingTrack(
            filePath: path,
            title: task.title,
            subtitle: task.uploader.isEmpty ? task.request.format.displayName : task.uploader,
            formatLabel: task.request.format.shortLabel,
            thumbnailURL: task.thumbnailURL
        )
        player.play(track: track)
        refreshAmbientPalette()
        if !wasSame {
            withAnimation(LiquidMotion.glassLens) {
                showLyricsOnStage = true
            }
            loadLyrics(filePath: path, title: task.title, artistHint: task.uploader, duration: task.request.durationHint)
        }
    }

    func playHistoryItem(_ item: HistoryItem) {
        let wasSame = player.isLoadedFile(item.filePath)
        let track = PlayingTrack(
            filePath: item.filePath,
            title: item.title,
            subtitle: item.uploader.isEmpty ? item.format.displayName : item.uploader,
            formatLabel: item.format.shortLabel,
            thumbnailURL: item.thumbnailURL
        )
        player.play(track: track)
        refreshAmbientPalette()
        if !wasSame {
            withAnimation(LiquidMotion.glassLens) {
                showLyricsOnStage = true
            }
            loadLyrics(filePath: item.filePath, title: item.title, artistHint: item.uploader, duration: item.durationSeconds)
        }
    }

    func loadLyrics(filePath: String?, title: String, artistHint: String, duration: Double?) {
        lyricsTask?.cancel()
        currentLyrics = nil
        isLoadingLyrics = true
        let expectedPath = filePath
        lyricsTask = Task { [weak self] in
            let found = await LyricsService.shared.fetchLyrics(
                filePath: filePath,
                title: title,
                artistHint: artistHint,
                duration: duration
            )
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard let self, self.player.currentTrack?.filePath == expectedPath else { return }
                withAnimation(LiquidMotion.glassSwap) {
                    self.currentLyrics = found
                    self.isLoadingLyrics = false
                }
            }
        }
    }

    func searchLyricsManually(query: String) {
        guard let track = player.currentTrack else { return }
        lyricsTask?.cancel()
        isLoadingLyrics = true
        let expectedPath = track.filePath
        let dur = player.duration > 0 ? player.duration : nil
        lyricsTask = Task { [weak self] in
            let found = await LyricsService.shared.manualSearch(
                customQuery: query,
                filePath: expectedPath,
                duration: dur
            )
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard let self, self.player.currentTrack?.filePath == expectedPath else { return }
                withAnimation(LiquidMotion.glassSwap) {
                    self.currentLyrics = found
                    self.isLoadingLyrics = false
                }
                if found == nil {
                    self.showToast(self.t("未找到「\(query)」的同步歌词", "No synced lyrics found for \"\(query)\""))
                }
            }
        }
    }

    func stopPlayer() {
        lyricsTask?.cancel()
        withAnimation(LiquidMotion.glassLens) {
            player.stopAndClose()
            showLyricsOnStage = false
            currentLyrics = nil
            isLoadingLyrics = false
        }
        refreshAmbientPalette()
    }

    func revealInFinder(path: String) {
        let url = URL(fileURLWithPath: path)
        guard FileManager.default.fileExists(atPath: path) else {
            showToast(t("文件不存在，可能已被移动或删除", "File not found — it may have been moved or deleted"))
            return
        }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func openFileExternally(path: String) {
        let url = URL(fileURLWithPath: path)
        guard FileManager.default.fileExists(atPath: path) else {
            showToast(t("文件不存在，可能已被移动或删除", "File not found — it may have been moved or deleted"))
            return
        }
        NSWorkspace.shared.open(url)
    }

    func openOutputFolder() {
        let url = URL(fileURLWithPath: outputDirectoryPath)
        NSWorkspace.shared.open(url)
    }

    func copyToClipboard(_ text: String, label: String? = nil) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        showToast(label ?? t("已复制到剪贴板", "Copied to clipboard"))
    }
}
