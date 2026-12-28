import Foundation

enum YtDlpError: LocalizedError {
    case toolNotFound(String)
    case cancelled
    case parseFailed(String)
    case downloadFailed(String)

    var errorDescription: String? {
        switch self {
        case .toolNotFound(let name):
            return L10n.t("未找到 \(name)，请先在设置中检查工具路径或一键更新引擎。", "\(name) not found — please check Settings.")
        case .cancelled:
            return L10n.t("任务已取消", "Task cancelled")
        case .parseFailed(let detail):
            return L10n.t("链接解析失败：\(detail)", "Failed to parse URL: \(detail)")
        case .downloadFailed(let detail):
            return L10n.t("下载失败：\(detail)", "Download failed: \(detail)")
        }
    }
}

final class ProcessCancellationHandle: @unchecked Sendable {
    private let lock = NSLock()
    private var process: Process?
    private var cancelled = false

    var isCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
    }

    func attach(_ process: Process) {
        lock.lock()
        self.process = process
        let shouldTerminate = cancelled
        lock.unlock()
        if shouldTerminate && process.isRunning {
            process.terminate()
        }
    }

    func cancel() {
        lock.lock()
        cancelled = true
        let current = process
        lock.unlock()
        if let current, current.isRunning {
            current.terminate()
        }
    }
}

struct DownloadProgressUpdate {
    var status: DownloadStatus?
    var progress: Double?
    var statusDetail: String?
    var speedText: String?
    var etaText: String?
    var logLine: String?
    var usedProxy: String?
}

struct DownloadResult {
    let outputFilePath: String
    let usedProxy: String?
}

enum YtDlpService {
    private static let fileMarker = "__TUNEDROP_FILE__:"
    private static let progressMarker = "__TUNEDROP_PROG__:"

    static func extractURLs(from rawInput: String) -> [String] {
        let separators = CharacterSet.whitespacesAndNewlines
        let tokens = rawInput
            .components(separatedBy: separators)
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "\"'<>()[]")) }
            .filter { $0.lowercased().hasPrefix("http://") || $0.lowercased().hasPrefix("https://") }
        var seen = Set<String>()
        return tokens.filter { seen.insert($0).inserted }
    }

    static func hasVideoAndPlaylistParams(_ urlString: String) -> Bool {
        guard let components = URLComponents(string: urlString),
              let items = components.queryItems else {
            return false
        }
        let hasV = items.contains { $0.name == "v" && !($0.value ?? "").isEmpty }
        let hasList = items.contains { $0.name == "list" && !($0.value ?? "").isEmpty }
        return hasV && hasList
    }

    static func isPurePlaylistURL(_ urlString: String) -> Bool {
        let lower = urlString.lowercased()
        if lower.contains("/playlist?") || lower.contains("/sets/") {
            return true
        }
        guard let components = URLComponents(string: urlString),
              let items = components.queryItems else {
            return false
        }
        let hasV = items.contains { $0.name == "v" && !($0.value ?? "").isEmpty }
        let hasList = items.contains { $0.name == "list" && !($0.value ?? "").isEmpty }
        return !hasV && hasList
    }

    // MARK: - Metadata Parsing

    static func fetchMetadata(
        url: String,
        allowPlaylist: Bool,
        settings: AppSettings,
        envInfo: EnvironmentInfo
    ) async throws -> MediaMetadata {
        guard let ytDlpPath = envInfo.ytDlp.path ?? EnvironmentService.locateExecutable("yt-dlp") else {
            throw YtDlpError.toolNotFound("yt-dlp")
        }

        let primaryProxy = ProxyService.resolvePrimaryProxy(mode: settings.proxyMode, manualURL: settings.manualProxyURL)

        do {
            return try await runMetadataFetch(
                ytDlpPath: ytDlpPath,
                url: url,
                allowPlaylist: allowPlaylist,
                proxy: primaryProxy,
                cookieBrowser: settings.cookieBrowser
            )
        } catch {
            // Automatic fallback to system proxy if configured as directWithFallback
            if settings.proxyMode == .directWithFallback,
               let fallbackProxy = ProxyService.detectSystemProxy().preferredURL,
               !fallbackProxy.isEmpty,
               isLikelyNetworkError(error.localizedDescription) {
                return try await runMetadataFetch(
                    ytDlpPath: ytDlpPath,
                    url: url,
                    allowPlaylist: allowPlaylist,
                    proxy: fallbackProxy,
                    cookieBrowser: settings.cookieBrowser
                )
            }
            throw error
        }
    }

    private static func runMetadataFetch(
        ytDlpPath: String,
        url: String,
        allowPlaylist: Bool,
        proxy: String?,
        cookieBrowser: CookieBrowser
    ) async throws -> MediaMetadata {
        var args: [String] = [
            "--dump-single-json",
            "--flat-playlist",
            "--no-warnings",
            "--socket-timeout", "18"
        ]
        args.append(allowPlaylist ? "--yes-playlist" : "--no-playlist")
        if cookieBrowser != .none {
            args.append(contentsOf: ["--cookies-from-browser", cookieBrowser.rawValue])
        }
        if let proxy {
            args.append(contentsOf: ["--proxy", proxy])
        }
        args.append(url)

        let (exitCode, stdout, stderr) = try await runCapturedProcess(executable: ytDlpPath, arguments: args)
        guard exitCode == 0 else {
            let reason = extractMeaningfulError(from: stderr.isEmpty ? stdout : stderr)
            throw YtDlpError.parseFailed(reason)
        }

        guard let data = stdout.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw YtDlpError.parseFailed(L10n.t("无法解析 yt-dlp 返回的媒体信息。", "Could not parse media metadata."))
        }

        let type = (json["_type"] as? String) ?? "video"
        let id = (json["id"] as? String) ?? UUID().uuidString
        let title = (json["title"] as? String) ?? L10n.t("未命名媒体", "Untitled Media")
        let uploader = (json["uploader"] as? String)
            ?? (json["channel"] as? String)
            ?? (json["artist"] as? String)
            ?? (json["creator"] as? String)
            ?? ""
        let duration = parseNumber(json["duration"])
        let thumbnail = extractBestThumbnail(from: json)
        let webpageURL = (json["webpage_url"] as? String) ?? url
        let extractor = (json["extractor_key"] as? String)
            ?? (json["extractor"] as? String)
            ?? "Web"

        var playlistEntries: [PlaylistEntry] = []
        if let rawEntries = json["entries"] as? [[String: Any]], !rawEntries.isEmpty {
            for (idx, entry) in rawEntries.enumerated() {
                let entryID = (entry["id"] as? String) ?? "\(id)-\(idx)"
                let entryTitle = (entry["title"] as? String) ?? L10n.t("曲目 \(idx + 1)", "Track \(idx + 1)")
                // Skip private/deleted entries with no usable URL
                if entryTitle == "[Deleted video]" || entryTitle == "[Private video]" {
                    continue
                }
                let entryURL = resolveEntryURL(entry: entry, fallbackExtractor: extractor)
                guard !entryURL.isEmpty else { continue }
                let entryUploader = (entry["uploader"] as? String)
                    ?? (entry["channel"] as? String)
                    ?? (entry["artist"] as? String)
                let entryDuration = parseNumber(entry["duration"])
                let entryThumb = extractBestThumbnail(from: entry)

                playlistEntries.append(PlaylistEntry(
                    id: entryID,
                    index: idx + 1,
                    title: entryTitle,
                    url: entryURL,
                    uploader: entryUploader,
                    duration: entryDuration,
                    thumbnailURL: entryThumb,
                    isSelected: true
                ))
            }
        }

        let isPlaylist = (type == "playlist" || !playlistEntries.isEmpty) && playlistEntries.count > 1
        let resolvedThumb = thumbnail ?? playlistEntries.first?.thumbnailURL

        return MediaMetadata(
            id: id,
            originalURL: url,
            title: title,
            uploader: uploader,
            duration: duration,
            thumbnailURL: resolvedThumb,
            webpageURL: webpageURL,
            extractor: extractor,
            isPlaylist: isPlaylist,
            playlistEntries: playlistEntries
        )
    }

    // MARK: - Download Execution

    static func download(
        request: DownloadRequest,
        settings: AppSettings,
        envInfo: EnvironmentInfo,
        cancellationHandle: ProcessCancellationHandle,
        onUpdate: @escaping (DownloadProgressUpdate) -> Void
    ) async throws -> DownloadResult {
        guard let ytDlpPath = envInfo.ytDlp.path ?? EnvironmentService.locateExecutable("yt-dlp") else {
            throw YtDlpError.toolNotFound("yt-dlp")
        }
        guard let ffmpegPath = envInfo.ffmpeg.path ?? EnvironmentService.locateExecutable("ffmpeg") else {
            throw YtDlpError.toolNotFound("ffmpeg")
        }
        let ffmpegDir = (ffmpegPath as NSString).deletingLastPathComponent

        // Ensure output directory exists
        let outDirURL = URL(fileURLWithPath: request.outputDirectoryPath, isDirectory: true)
        try FileManager.default.createDirectory(at: outDirURL, withIntermediateDirectories: true)

        let primaryProxy = ProxyService.resolvePrimaryProxy(mode: settings.proxyMode, manualURL: settings.manualProxyURL)

        do {
            return try await runDownloadAttempt(
                ytDlpPath: ytDlpPath,
                ffmpegPath: ffmpegPath,
                ffmpegDir: ffmpegDir,
                request: request,
                proxy: primaryProxy,
                cookieBrowser: settings.cookieBrowser,
                cancellationHandle: cancellationHandle,
                onUpdate: onUpdate
            )
        } catch {
            if cancellationHandle.isCancelled {
                throw YtDlpError.cancelled
            }
            if settings.proxyMode == .directWithFallback,
               let fallbackProxy = ProxyService.detectSystemProxy().preferredURL,
               !fallbackProxy.isEmpty,
               isLikelyNetworkError(error.localizedDescription) {
                onUpdate(DownloadProgressUpdate(
                    status: .preparing,
                    progress: 0.02,
                    statusDetail: L10n.t("直连失败，自动切换系统代理 \(fallbackProxy) 重试...", "Direct failed, retrying via proxy \(fallbackProxy)..."),
                    speedText: "",
                    etaText: "",
                    logLine: "[TuneDrop] \(L10n.t("直连失败，正在通过 macOS 系统代理 \(fallbackProxy) 自动重试...", "Direct failed, retrying via macOS proxy \(fallbackProxy)..."))",
                    usedProxy: fallbackProxy
                ))
                return try await runDownloadAttempt(
                    ytDlpPath: ytDlpPath,
                    ffmpegPath: ffmpegPath,
                    ffmpegDir: ffmpegDir,
                    request: request,
                    proxy: fallbackProxy,
                    cookieBrowser: settings.cookieBrowser,
                    cancellationHandle: cancellationHandle,
                    onUpdate: onUpdate
                )
            }
            throw error
        }
    }

    private static func runDownloadAttempt(
        ytDlpPath: String,
        ffmpegPath: String,
        ffmpegDir: String,
        request: DownloadRequest,
        proxy: String?,
        cookieBrowser: CookieBrowser,
        cancellationHandle: ProcessCancellationHandle,
        onUpdate: @escaping (DownloadProgressUpdate) -> Void
    ) async throws -> DownloadResult {
        let outputTemplate = buildOutputTemplate(for: request)
        var args: [String] = [
            "--newline",
            "--no-quiet",
            "--progress",
            "--no-simulate",
            "--no-playlist",
            "--force-overwrites",
            "--socket-timeout", "20",
            "--ffmpeg-location", ffmpegDir,
            "--progress-template", "download:\(progressMarker)%(progress._percent_str)s|%(progress._speed_str)s|%(progress._eta_str)s",
            "--print", "after_move:\(fileMarker)%(filepath)s"
        ]

        if cookieBrowser != .none {
            args.append(contentsOf: ["--cookies-from-browser", cookieBrowser.rawValue])
        }

        if let proxy {
            args.append(contentsOf: ["--proxy", proxy])
        }

        // Effective clip range: for M4R iPhone ringtone, automatically cap duration to <= 40s!
        let effectiveClip: ClipRange?
        if request.format.isRingtone {
            if let clip = request.clipRange, clip.duration > 0.2 {
                effectiveClip = ClipRange(startSeconds: clip.startSeconds, endSeconds: min(clip.endSeconds, clip.startSeconds + 40.0))
            } else {
                effectiveClip = ClipRange(startSeconds: 0, endSeconds: min(40.0, request.durationHint ?? 40.0))
            }
        } else {
            effectiveClip = request.clipRange
        }

        if request.format.isVideo {
            args.append(contentsOf: [
                "-f", request.videoQuality.ytDlpFormatSelector,
                "--merge-output-format", "mp4"
            ])
        } else {
            // M4R exports first as M4A (AAC), then cleanly post-processes/renames to .m4r
            let ytAudioFmt = request.format.isRingtone ? "m4a" : request.format.rawValue
            args.append(contentsOf: [
                "-x",
                "--audio-format", ytAudioFmt,
                "--audio-quality", request.format.supportsAudioBitrateChoice ? request.audioQuality.rawValue : "0"
            ])
        }

        if let clip = effectiveClip, clip.duration > 0.2 {
            args.append(contentsOf: [
                "--download-sections", clip.ytDlpSectionArg,
                "--force-keyframes-at-cuts"
            ])
        }

        if request.embedMetadata {
            args.append("--embed-metadata")
        }
        if request.embedThumbnail && request.format.supportsEmbeddedThumbnail {
            args.append("--embed-thumbnail")
        }

        args.append(contentsOf: ["-o", outputTemplate, request.url])

        let displayedProxy = (proxy?.isEmpty == false) ? proxy : nil
        onUpdate(DownloadProgressUpdate(
            status: .preparing,
            progress: 0.03,
            statusDetail: displayedProxy != nil ? L10n.t("正在通过代理 \(displayedProxy!) 解析媒体流...", "Resolving stream via \(displayedProxy!)...") : L10n.t("正在解析媒体流...", "Resolving media stream..."),
            speedText: "",
            etaText: "",
            logLine: "[TuneDrop] \(L10n.t("启动下载", "Starting")): \(request.format.displayName)" + (request.clipRange != nil ? " | \(request.clipRange!.displayRange)" : ""),
            usedProxy: displayedProxy
        ))

        let expectedDuration = request.clipRange?.duration ?? request.durationHint

        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: ytDlpPath)
                process.arguments = args
                process.environment = EnvironmentService.augmentedEnvironment()

                let stdoutPipe = Pipe()
                let stderrPipe = Pipe()
                process.standardOutput = stdoutPipe
                process.standardError = stderrPipe

                cancellationHandle.attach(process)

                let lineQueue = DispatchQueue(label: "com.tunedrop.ytdlp.stream")
                var stdoutBuffer = Data()
                var stderrBuffer = Data()
                var capturedFilePath: String?
                var fallbackFilePath: String?
                var stderrLines: [String] = []

                func handleLine(_ rawLine: String, isStderr: Bool) {
                    let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !line.isEmpty else { return }

                    if isStderr {
                        stderrLines.append(line)
                        if stderrLines.count > 60 { stderrLines.removeFirst() }
                    }

                    // 1. Final output path marker
                    if line.hasPrefix(fileMarker) {
                        let path = String(line.dropFirst(fileMarker.count)).trimmingCharacters(in: .whitespacesAndNewlines)
                        if !path.isEmpty {
                            capturedFilePath = path
                        }
                        return
                    }

                    // 2. Structured yt-dlp download progress
                    if line.hasPrefix(progressMarker) {
                        let payload = String(line.dropFirst(progressMarker.count))
                        let parts = payload.split(separator: "|", omittingEmptySubsequences: false).map {
                            String($0).trimmingCharacters(in: .whitespaces)
                        }
                        let pctString = parts.indices.contains(0) ? parts[0].replacingOccurrences(of: "%", with: "") : ""
                        let speed = parts.indices.contains(1) ? parts[1] : ""
                        let eta = parts.indices.contains(2) ? parts[2] : ""
                        let pctValue = Double(pctString).map { min(max($0 / 100.0, 0), 1.0) }
                        let scaledProgress = pctValue.map { 0.05 + $0 * 0.85 }
                        onUpdate(DownloadProgressUpdate(
                            status: .downloading,
                            progress: scaledProgress,
                            statusDetail: pctValue != nil ? String(format: L10n.t("正在下载 %.1f%%", "Downloading %.1f%%"), pctValue! * 100) : L10n.t("正在下载...", "Downloading..."),
                            speedText: speed == "Unknown B/s" || speed == "N/A" ? "" : speed,
                            etaText: eta == "Unknown" || eta == "N/A" ? "" : L10n.t("剩余 \(eta)", "ETA \(eta)"),
                            logLine: nil,
                            usedProxy: displayedProxy
                        ))
                        return
                    }

                    // 3. FFmpeg section-download progress: "size= 147KiB time=00:00:08.50 bitrate=... speed=3.5x"
                    if line.contains("time=") && (line.contains("size=") || line.contains("bitrate=")) {
                        if let currentSec = extractFfmpegTimeSeconds(from: line) {
                            let speedStr = extractRegexFirstGroup(pattern: #"speed=\s*([^\s]+)"#, in: line) ?? ""
                            var progressVal: Double? = nil
                            if let total = expectedDuration, total > 0 {
                                let ratio = min(max(currentSec / total, 0), 1.0)
                                progressVal = 0.08 + ratio * 0.82
                            }
                            let detail: String
                            if let total = expectedDuration, total > 0 {
                                detail = L10n.t("正在精准截取 \(TimeFormatting.formatCompact(currentSec)) / \(TimeFormatting.formatCompact(total))", "Trimming \(TimeFormatting.formatCompact(currentSec)) / \(TimeFormatting.formatCompact(total))")
                            } else {
                                detail = L10n.t("正在流式截取 \(TimeFormatting.formatCompact(currentSec))", "Trimming stream \(TimeFormatting.formatCompact(currentSec))")
                            }
                            onUpdate(DownloadProgressUpdate(
                                status: .downloading,
                                progress: progressVal,
                                statusDetail: detail,
                                speedText: speedStr.isEmpty || speedStr == "N/A" ? "" : L10n.t("速度 \(speedStr)", speedStr),
                                etaText: "",
                                logLine: nil,
                                usedProxy: displayedProxy
                            ))
                        }
                        return
                    }

                    // 4. Stage detection & fallback file path capture
                    if line.hasPrefix("[ExtractAudio] Destination: ") {
                        let path = String(line.dropFirst("[ExtractAudio] Destination: ".count))
                        fallbackFilePath = path
                        onUpdate(DownloadProgressUpdate(
                            status: .converting,
                            progress: 0.93,
                            statusDetail: L10n.t("正在转换为 \(request.format.shortLabel)...", "Converting to \(request.format.shortLabel)..."),
                            speedText: "",
                            etaText: "",
                            logLine: line,
                            usedProxy: displayedProxy
                        ))
                        return
                    }

                    if line.hasPrefix("[Merger] Merging formats into \"") && line.hasSuffix("\"") {
                        let inner = line.dropFirst("[Merger] Merging formats into \"".count).dropLast()
                        fallbackFilePath = String(inner)
                        onUpdate(DownloadProgressUpdate(
                            status: .converting,
                            progress: 0.94,
                            statusDetail: L10n.t("正在封装 MP4 视频...", "Muxing MP4 video..."),
                            speedText: "",
                            etaText: "",
                            logLine: line,
                            usedProxy: displayedProxy
                        ))
                        return
                    }

                    if line.hasPrefix("[Metadata]") {
                        onUpdate(DownloadProgressUpdate(
                            status: .converting,
                            progress: 0.96,
                            statusDetail: L10n.t("正在写入歌曲元数据...", "Embedding metadata..."),
                            speedText: "",
                            etaText: "",
                            logLine: line,
                            usedProxy: displayedProxy
                        ))
                        return
                    }

                    if line.hasPrefix("[EmbedThumbnail]") || line.hasPrefix("[ThumbnailsConvertor]") {
                        onUpdate(DownloadProgressUpdate(
                            status: .converting,
                            progress: 0.98,
                            statusDetail: L10n.t("正在嵌入歌曲封面...", "Embedding album artwork..."),
                            speedText: "",
                            etaText: "",
                            logLine: line,
                            usedProxy: displayedProxy
                        ))
                        return
                    }

                    if line.hasPrefix("[download] Destination: ") {
                        let path = String(line.dropFirst("[download] Destination: ".count))
                        if fallbackFilePath == nil {
                            fallbackFilePath = path
                        }
                        onUpdate(DownloadProgressUpdate(
                            status: .downloading,
                            progress: 0.08,
                            statusDetail: L10n.t("开始下载音频流...", "Downloading audio stream..."),
                            speedText: "",
                            etaText: "",
                            logLine: line,
                            usedProxy: displayedProxy
                        ))
                        return
                    }

                    // Skip verbose ffmpeg metadata dump noise in UI logs, keep yt-dlp & error lines
                    if !isStderr || line.hasPrefix("ERROR:") || line.hasPrefix("WARNING:") {
                        onUpdate(DownloadProgressUpdate(logLine: line))
                    }
                }

                func consumeData(_ data: Data, buffer: inout Data, isStderr: Bool) {
                    buffer.append(data)
                    while let range = buffer.firstRange(of: Data([0x0A])) ?? buffer.firstRange(of: Data([0x0D])) {
                        let lineData = buffer.subdata(in: 0..<range.lowerBound)
                        buffer.removeSubrange(0..<range.upperBound)
                        if let str = String(data: lineData, encoding: .utf8) {
                            handleLine(str, isStderr: isStderr)
                        }
                    }
                }

                stdoutPipe.fileHandleForReading.readabilityHandler = { handle in
                    let data = handle.availableData
                    guard !data.isEmpty else { return }
                    lineQueue.async {
                        consumeData(data, buffer: &stdoutBuffer, isStderr: false)
                    }
                }

                stderrPipe.fileHandleForReading.readabilityHandler = { handle in
                    let data = handle.availableData
                    guard !data.isEmpty else { return }
                    lineQueue.async {
                        consumeData(data, buffer: &stderrBuffer, isStderr: true)
                    }
                }

                do {
                    try process.run()
                    process.waitUntilExit()

                    stdoutPipe.fileHandleForReading.readabilityHandler = nil
                    stderrPipe.fileHandleForReading.readabilityHandler = nil

                    let remainingOut = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
                    let remainingErr = stderrPipe.fileHandleForReading.readDataToEndOfFile()

                    lineQueue.sync {
                        if !remainingOut.isEmpty {
                            consumeData(remainingOut, buffer: &stdoutBuffer, isStderr: false)
                        }
                        if !stdoutBuffer.isEmpty, let tail = String(data: stdoutBuffer, encoding: .utf8) {
                            handleLine(tail, isStderr: false)
                        }
                        if !remainingErr.isEmpty {
                            consumeData(remainingErr, buffer: &stderrBuffer, isStderr: true)
                        }
                        if !stderrBuffer.isEmpty, let tail = String(data: stderrBuffer, encoding: .utf8) {
                            handleLine(tail, isStderr: true)
                        }
                    }

                    if cancellationHandle.isCancelled {
                        continuation.resume(throwing: YtDlpError.cancelled)
                        return
                    }

                    guard process.terminationStatus == 0 else {
                        let combinedErr = stderrLines.joined(separator: "\n")
                        continuation.resume(throwing: YtDlpError.downloadFailed(extractMeaningfulError(from: combinedErr)))
                        return
                    }

                    if let rawFinalPath = capturedFilePath ?? fallbackFilePath {
                        var finalPath = rawFinalPath
                        // Post-process audio fade-in/fade-out and/or M4R iPhone ringtone container
                        if !request.format.isVideo && (request.enableFadeInOut || request.format.isRingtone),
                           FileManager.default.fileExists(atPath: finalPath) {
                            onUpdate(DownloadProgressUpdate(
                                status: .converting,
                                progress: 0.99,
                                statusDetail: request.format.isRingtone ? L10n.t("正在生成 iPhone 铃声 (.m4r)...", "Creating iPhone ringtone (.m4r)...") : L10n.t("正在处理音频淡入淡出...", "Applying smooth fade in/out..."),
                                speedText: "",
                                etaText: "",
                                logLine: "[TuneDrop] \(L10n.t("执行音频后处理...", "Post-processing audio..."))",
                                usedProxy: displayedProxy
                            ))
                            if let processed = Self.postProcessAudioSync(
                                inputPath: finalPath,
                                format: request.format,
                                enableFade: request.enableFadeInOut,
                                ffmpegPath: ffmpegPath,
                                expectedDuration: expectedDuration
                            ) {
                                finalPath = processed
                            }
                        }
                        continuation.resume(returning: DownloadResult(outputFilePath: finalPath, usedProxy: displayedProxy))
                    } else {
                        continuation.resume(throwing: YtDlpError.downloadFailed(L10n.t("下载已结束，但未能定位输出文件。", "Download finished, but output file could not be located.")))
                    }
                } catch {
                    continuation.resume(throwing: YtDlpError.downloadFailed(error.localizedDescription))
                }
            }
        }
    }

    // MARK: - Helpers

    private static func buildOutputTemplate(for request: DownloadRequest) -> String {
        let dir = request.outputDirectoryPath
        let custom = request.customFileName?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")

        let baseName: String
        if let custom, !custom.isEmpty {
            // Strip matching extension if user typed it
            let extSuffix = ".\(request.format.rawValue)"
            if custom.lowercased().hasSuffix(extSuffix) {
                baseName = String(custom.dropLast(extSuffix.count))
            } else {
                baseName = custom
            }
        } else if let clip = request.clipRange, clip.duration > 0.2 {
            let startTag = TimeFormatting.formatCompact(clip.startSeconds).replacingOccurrences(of: ":", with: "-")
            let endTag = TimeFormatting.formatCompact(clip.endSeconds).replacingOccurrences(of: ":", with: "-")
            baseName = "%(title)s [\(startTag)_\(endTag)]"
        } else {
            baseName = "%(title)s"
        }

        return (dir as NSString).appendingPathComponent("\(baseName).%(ext)s")
    }

    private static func runCapturedProcess(executable: String, arguments: [String]) async throws -> (Int32, String, String) {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: executable)
                process.arguments = arguments
                process.environment = EnvironmentService.augmentedEnvironment()

                let outPipe = Pipe()
                let errPipe = Pipe()
                process.standardOutput = outPipe
                process.standardError = errPipe

                var outData = Data()
                var errData = Data()
                let group = DispatchGroup()

                do {
                    try process.run()

                    group.enter()
                    DispatchQueue.global(qos: .userInitiated).async {
                        outData = outPipe.fileHandleForReading.readDataToEndOfFile()
                        group.leave()
                    }

                    group.enter()
                    DispatchQueue.global(qos: .userInitiated).async {
                        errData = errPipe.fileHandleForReading.readDataToEndOfFile()
                        group.leave()
                    }

                    process.waitUntilExit()
                    group.wait()

                    let stdout = String(data: outData, encoding: .utf8) ?? ""
                    let stderr = String(data: errData, encoding: .utf8) ?? ""
                    continuation.resume(returning: (process.terminationStatus, stdout, stderr))
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private static func parseNumber(_ value: Any?) -> Double? {
        if let d = value as? Double { return d }
        if let i = value as? Int { return Double(i) }
        if let n = value as? NSNumber { return n.doubleValue }
        if let s = value as? String { return Double(s) }
        return nil
    }

    private static func extractBestThumbnail(from dict: [String: Any]) -> String? {
        if let thumb = dict["thumbnail"] as? String, !thumb.isEmpty {
            return thumb
        }
        if let thumbs = dict["thumbnails"] as? [[String: Any]], !thumbs.isEmpty {
            for item in thumbs.reversed() {
                if let url = item["url"] as? String, !url.isEmpty {
                    return url
                }
            }
        }
        return nil
    }

    private static func resolveEntryURL(entry: [String: Any], fallbackExtractor: String) -> String {
        if let web = entry["webpage_url"] as? String, web.hasPrefix("http") {
            return web
        }
        if let rawURL = entry["url"] as? String {
            if rawURL.hasPrefix("http://") || rawURL.hasPrefix("https://") {
                return rawURL
            }
            let ieKey = ((entry["ie_key"] as? String) ?? fallbackExtractor).lowercased()
            if ieKey.contains("youtube") && !rawURL.isEmpty {
                return "https://www.youtube.com/watch?v=\(rawURL)"
            }
        }
        if let id = entry["id"] as? String, fallbackExtractor.lowercased().contains("youtube") {
            return "https://www.youtube.com/watch?v=\(id)"
        }
        return ""
    }

    private static func extractFfmpegTimeSeconds(from line: String) -> Double? {
        guard let raw = extractRegexFirstGroup(pattern: #"time=(-?\d{2}:\d{2}:\d{2}(?:\.\d+)?)"#, in: line) else {
            return nil
        }
        if raw.hasPrefix("-") { return 0 }
        return TimeFormatting.parseTimecode(raw)
    }

    private static func extractRegexFirstGroup(pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              match.numberOfRanges >= 2,
              let range = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return String(text[range])
    }

    /// Applies smooth fade-in/fade-out and/or remuxes to iPhone .m4r ringtone format cleanly using bundled ffmpeg
    private static func postProcessAudioSync(
        inputPath: String,
        format: MediaFormat,
        enableFade: Bool,
        ffmpegPath: String,
        expectedDuration: Double?
    ) -> String? {
        let inputURL = URL(fileURLWithPath: inputPath)
        let targetExt = format.isRingtone ? "m4r" : inputURL.pathExtension
        let finalURL = format.isRingtone
            ? inputURL.deletingPathExtension().appendingPathExtension("m4r")
            : inputURL

        // Fast path: ringtone without fade -> direct remux/rename to .m4r
        if format.isRingtone && !enableFade {
            let tempOut = inputURL.deletingLastPathComponent().appendingPathComponent(".tmp_\(UUID().uuidString).m4r")
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: ffmpegPath)
            proc.arguments = ["-y", "-i", inputPath, "-t", "40", "-c:a", "aac", "-b:a", "192k", "-f", "ipod", tempOut.path]
            proc.standardOutput = Pipe()
            proc.standardError = Pipe()
            if (try? proc.run()) != nil {
                proc.waitUntilExit()
                if proc.terminationStatus == 0, FileManager.default.fileExists(atPath: tempOut.path) {
                    try? FileManager.default.removeItem(at: inputURL)
                    try? FileManager.default.removeItem(at: finalURL)
                    try? FileManager.default.moveItem(at: tempOut, to: finalURL)
                    return finalURL.path
                }
            }
            try? FileManager.default.removeItem(at: tempOut)
            // Fallback simple rename if remux failed
            try? FileManager.default.removeItem(at: finalURL)
            try? FileManager.default.moveItem(at: inputURL, to: finalURL)
            return finalURL.path
        }

        // Probe exact duration for fade-out start timestamp
        let probedDur: Double = {
            if let ffprobe = EnvironmentService.locateExecutable("ffprobe") {
                let p = Process()
                p.executableURL = URL(fileURLWithPath: ffprobe)
                p.arguments = ["-v", "error", "-show_entries", "format=duration", "-of", "default=noprint_wrappers=1:nokey=1", inputPath]
                let pipe = Pipe()
                p.standardOutput = pipe
                p.standardError = Pipe()
                if (try? p.run()) != nil {
                    p.waitUntilExit()
                    let s = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
                        .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    if let v = Double(s), v > 0.5 { return v }
                }
            }
            return max(4.0, expectedDuration ?? 30.0)
        }()

        let cappedDur = format.isRingtone ? min(probedDur, 40.0) : probedDur
        let fadeIn = min(1.5, cappedDur * 0.22)
        let fadeOut = min(2.0, cappedDur * 0.25)
        let fadeOutStart = max(0, cappedDur - fadeOut)
        let filter = String(format: "afade=t=in:st=0:d=%.2f,afade=t=out:st=%.2f:d=%.2f", fadeIn, fadeOutStart, fadeOut)

        let tempOut = inputURL.deletingLastPathComponent().appendingPathComponent(".tmp_\(UUID().uuidString).\(targetExt)")
        var ffArgs = ["-y", "-i", inputPath]
        if format.isRingtone {
            ffArgs.append(contentsOf: ["-t", "40"])
        }
        ffArgs.append(contentsOf: ["-af", filter, "-map", "0:a", "-map_metadata", "0"])
        if !format.isRingtone && format.supportsEmbeddedThumbnail {
            // Preserve embedded cover art stream if present
            ffArgs.append(contentsOf: ["-map", "0:v?", "-c:v", "copy"])
        }
        switch format {
        case .mp3:
            ffArgs.append(contentsOf: ["-c:a", "libmp3lame", "-q:a", "0", "-id3v2_version", "3"])
        case .m4a:
            ffArgs.append(contentsOf: ["-c:a", "aac", "-b:a", "256k"])
        case .m4r:
            ffArgs.append(contentsOf: ["-c:a", "aac", "-b:a", "192k", "-f", "ipod"])
        case .flac:
            ffArgs.append(contentsOf: ["-c:a", "flac"])
        case .wav:
            ffArgs.append(contentsOf: ["-c:a", "pcm_s16le"])
        case .mp4:
            return inputPath
        }
        ffArgs.append(tempOut.path)

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: ffmpegPath)
        proc.arguments = ffArgs
        proc.standardOutput = Pipe()
        proc.standardError = Pipe()
        if (try? proc.run()) != nil {
            proc.waitUntilExit()
            if proc.terminationStatus == 0, FileManager.default.fileExists(atPath: tempOut.path) {
                try? FileManager.default.removeItem(at: inputURL)
                if finalURL != inputURL {
                    try? FileManager.default.removeItem(at: finalURL)
                }
                try? FileManager.default.moveItem(at: tempOut, to: finalURL)
                return finalURL.path
            }
        }
        try? FileManager.default.removeItem(at: tempOut)
        return inputPath
    }

    static func extractMeaningfulError(from raw: String) -> String {
        let lines = raw
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let core = lines.last(where: { $0.hasPrefix("ERROR:") })
            .map { String($0.dropFirst("ERROR:".count)).trimmingCharacters(in: .whitespaces) }
            ?? lines.last
            ?? L10n.t("未知错误，请展开日志查看详情。", "Unknown error — expand log for details.")
        return translateFriendlyError(core)
    }

    static func translateFriendlyError(_ raw: String) -> String {
        let lower = raw.lowercased()
        if lower.contains("sign in to confirm") || lower.contains("not a bot") || lower.contains("use --cookies") {
            return L10n.t("平台触发登录校验：请在「设置」开启「浏览器 Cookie（Chrome/Edge）」后重试。", "Bot check triggered: enable Browser Cookies (Chrome/Edge/Safari) in Settings and retry.")
        }
        if lower.contains("private video") || lower.contains("members-only") || lower.contains("login required") || lower.contains("sign in") {
            return L10n.t("该内容需要登录或会员权限：可在「设置」绑定已登录该站点的浏览器 Cookie。", "Login or membership required: bind your signed-in Browser Cookies in Settings.")
        }
        if lower.contains("unable to open browser") || lower.contains("could not copy") || lower.contains("cookie") && lower.contains("database") {
            return L10n.t("读取浏览器 Cookie 被占用：请先临时关闭该浏览器窗口，或换选其他浏览器重试。", "Browser cookie database is locked: close the browser briefly or pick another browser in Settings.")
        }
        if lower.contains("timed out") || lower.contains("timeout") || lower.contains("connection refused") || lower.contains("failed to resolve") || lower.contains("urlopen error") {
            return L10n.t("网络连接超时：访问海外站点请开启系统代理，国内站点可切换到 B 站搜索。", "Network timed out: check your internet connection or proxy settings in Settings.")
        }
        if lower.contains("unsupported url") {
            return L10n.t("暂不支持该链接格式，请复制完整的视频或音频页面链接。", "Unsupported URL format. Please paste a full media page URL.")
        }
        if lower.contains("video unavailable") || lower.contains("removed") {
            return L10n.t("原视频已失效或被作者下架，换一条链接或搜其他版本试试。", "This media is unavailable or has been removed.")
        }
        return raw
    }

    private static func isLikelyNetworkError(_ message: String) -> Bool {
        let lower = message.lowercased()
        let markers = [
            "timed out", "timeout", "unable to download", "connection refused",
            "connection reset", "failed to resolve", "nodename nor servname",
            "network is unreachable", "urlopen error", "ssl", "proxy", "eof occurred"
        ]
        return markers.contains { lower.contains($0) }
    }
}
