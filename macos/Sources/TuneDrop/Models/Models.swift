import Foundation

// MARK: - Navigation

enum SidebarTab: String, CaseIterable, Identifiable {
    case download = "发现与下载"
    case queue = "队列"
    case history = "音乐库"
    case settings = "设置"

    var id: String { rawValue }

    var shortTitle: String {
        switch self {
        case .download: return L10n.t("下载", "Discover")
        case .queue: return L10n.t("队列", "Queue")
        case .history: return L10n.t("音乐库", "Library")
        case .settings: return L10n.t("设置", "Settings")
        }
    }

    var systemImage: String {
        switch self {
        case .download: return "waveform.and.mic"
        case .queue: return "arrow.down.circle"
        case .history: return "music.note.list"
        case .settings: return "slider.horizontal.3"
        }
    }
}

// MARK: - Output Formats & Quality

enum MediaFormat: String, CaseIterable, Identifiable, Codable {
    case mp3
    case m4a
    case flac
    case wav
    case m4r
    case mp4

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .mp3: return "MP3"
        case .m4a: return "M4A"
        case .flac: return L10n.t("FLAC 无损", "FLAC Lossless")
        case .wav: return L10n.t("WAV 无损", "WAV Lossless")
        case .m4r: return L10n.t("M4R 铃声", "M4R Ringtone")
        case .mp4: return L10n.t("MP4 原视频", "MP4 Video")
        }
    }

    var shortLabel: String {
        rawValue.uppercased()
    }

    var subtitle: String {
        switch self {
        case .mp3: return L10n.t("通用高兼容音频", "Universal compatible audio")
        case .m4a: return L10n.t("Apple 生态优选 AAC", "High-efficiency AAC audio")
        case .flac: return L10n.t("无损压缩音频", "Lossless compressed audio")
        case .wav: return L10n.t("未压缩 PCM（不支持封面嵌入）", "Uncompressed PCM (no artwork embed)")
        case .m4r: return L10n.t("iPhone 专属铃声（自动限制 40 秒内）", "iPhone ringtone (auto-capped ≤ 40s)")
        case .mp4: return L10n.t("保留高清视频与音轨", "Full HD video with audio")
        }
    }

    var isVideo: Bool {
        self == .mp4
    }

    var isRingtone: Bool {
        self == .m4r
    }

    var isLossless: Bool {
        self == .flac || self == .wav
    }

    var supportsAudioBitrateChoice: Bool {
        self == .mp3 || self == .m4a || self == .m4r
    }

    var supportsEmbeddedThumbnail: Bool {
        self != .wav && self != .m4r
    }

    var supportsEmbeddedMetadata: Bool {
        true
    }
}

enum AudioQuality: String, CaseIterable, Identifiable, Codable {
    case bestV0 = "0"
    case kbps320 = "320K"
    case kbps256 = "256K"
    case kbps192 = "192K"
    case kbps128 = "128K"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .bestV0: return L10n.t("最高音质 (V0)", "Best Quality (V0)")
        case .kbps320: return "320 kbps"
        case .kbps256: return "256 kbps"
        case .kbps192: return "192 kbps"
        case .kbps128: return "128 kbps"
        }
    }
}

enum VideoQuality: String, CaseIterable, Identifiable, Codable {
    case best = "best"
    case p2160 = "2160"
    case p1080 = "1080"
    case p720 = "720"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .best: return L10n.t("最高画质", "Best Quality")
        case .p2160: return "4K (2160p)"
        case .p1080: return L10n.t("1080p 高清", "1080p HD")
        case .p720: return L10n.t("720p 标清", "720p SD")
        }
    }

    var ytDlpFormatSelector: String {
        switch self {
        case .best:
            return "bv*[ext=mp4]+ba[ext=m4a]/b[ext=mp4]/bv*+ba/b"
        case .p2160:
            return "bv*[height<=2160][ext=mp4]+ba[ext=m4a]/bv*[height<=2160]+ba/b[height<=2160]/b"
        case .p1080:
            return "bv*[height<=1080][ext=mp4]+ba[ext=m4a]/bv*[height<=1080]+ba/b[height<=1080]/b"
        case .p720:
            return "bv*[height<=720][ext=mp4]+ba[ext=m4a]/bv*[height<=720]+ba/b[height<=720]/b"
        }
    }
}

// MARK: - Browser Cookies (Anti-Bot & High-Quality Auth)

enum CookieBrowser: String, CaseIterable, Identifiable, Codable {
    case none = "none"
    case chrome = "chrome"
    case edge = "edge"
    case safari = "safari"
    case firefox = "firefox"
    case brave = "brave"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .none: return L10n.t("关闭（默认免登录）", "Off (No Login)")
        case .chrome: return "Google Chrome"
        case .edge: return "Microsoft Edge"
        case .safari: return "Safari"
        case .firefox: return "Firefox"
        case .brave: return "Brave"
        }
    }
}

// MARK: - Playback Repeat Mode

enum PlaybackRepeatMode: String, CaseIterable, Identifiable, Codable {
    case sequence
    case repeatOne
    case shuffle

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .sequence: return "repeat"
        case .repeatOne: return "repeat.1"
        case .shuffle: return "shuffle"
        }
    }

    var label: String {
        switch self {
        case .sequence: return L10n.t("列表循环", "Repeat All")
        case .repeatOne: return L10n.t("单曲循环", "Repeat One")
        case .shuffle: return L10n.t("随机播放", "Shuffle")
        }
    }

    var next: PlaybackRepeatMode {
        switch self {
        case .sequence: return .repeatOne
        case .repeatOne: return .shuffle
        case .shuffle: return .sequence
        }
    }
}

// MARK: - Proxy Configuration

enum ProxyMode: String, CaseIterable, Identifiable, Codable {
    case autoSystem = "auto"
    case directWithFallback = "fallback"
    case manual = "manual"
    case disabled = "disabled"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .autoSystem: return L10n.t("自动使用 macOS 系统代理（推荐）", "Auto System Proxy (Recommended)")
        case .directWithFallback: return L10n.t("直连优先，失败时自动切换系统代理", "Direct First, Fallback to System Proxy")
        case .manual: return L10n.t("手动指定代理地址", "Manual Proxy URL")
        case .disabled: return L10n.t("禁用代理（强制直连）", "Disable Proxy (Direct Only)")
        }
    }

    var descriptionText: String {
        switch self {
        case .autoSystem:
            return L10n.t(
                "自动读取系统网络设置的 HTTP/HTTPS/SOCKS 代理；未开启系统代理时自动直连。",
                "Automatically detects macOS HTTP/HTTPS/SOCKS system proxy; connects directly if none is active."
            )
        case .directWithFallback:
            return L10n.t(
                "先尝试直接连接，如果超时或连接失败则自动读取 macOS 系统代理重试。",
                "Connects directly first, then automatically retries via system proxy if unreachable."
            )
        case .manual:
            return L10n.t(
                "始终使用你手动填写的代理地址（例如 http://127.0.0.1:7890 或 socks5://127.0.0.1:1080）。",
                "Always routes through your custom proxy URL (e.g. http://127.0.0.1:7890 or socks5://127.0.0.1:1080)."
            )
        case .disabled:
            return L10n.t(
                "忽略系统代理设置，强制通过本地直连访问。",
                "Ignores system proxy settings and always connects directly."
            )
        }
    }
}

// MARK: - App Settings (Backward-Compatible Codable)

struct AppSettings: Codable, Equatable {
    var outputDirectoryPath: String
    var defaultFormat: MediaFormat
    var defaultAudioQuality: AudioQuality
    var defaultVideoQuality: VideoQuality
    var embedMetadata: Bool
    var embedThumbnail: Bool
    var saveLyricsFile: Bool
    var cookieBrowser: CookieBrowser
    var proxyMode: ProxyMode
    var manualProxyURL: String
    var maxConcurrentDownloads: Int
    var filenameTemplate: String
    var language: AppLanguage

    static var `default`: AppSettings {
        let musicPath = FileManager.default.urls(for: .musicDirectory, in: .userDomainMask).first?.path
            ?? (NSHomeDirectory() + "/Music")
        return AppSettings(
            outputDirectoryPath: musicPath,
            defaultFormat: .mp3,
            defaultAudioQuality: .bestV0,
            defaultVideoQuality: .p1080,
            embedMetadata: true,
            embedThumbnail: true,
            saveLyricsFile: true,
            cookieBrowser: .none,
            proxyMode: .autoSystem,
            manualProxyURL: "http://127.0.0.1:7890",
            maxConcurrentDownloads: 2,
            filenameTemplate: "%(title)s",
            language: .system
        )
    }

    init(
        outputDirectoryPath: String,
        defaultFormat: MediaFormat,
        defaultAudioQuality: AudioQuality,
        defaultVideoQuality: VideoQuality,
        embedMetadata: Bool,
        embedThumbnail: Bool,
        saveLyricsFile: Bool,
        cookieBrowser: CookieBrowser,
        proxyMode: ProxyMode,
        manualProxyURL: String,
        maxConcurrentDownloads: Int,
        filenameTemplate: String,
        language: AppLanguage = .system
    ) {
        self.outputDirectoryPath = outputDirectoryPath
        self.defaultFormat = defaultFormat
        self.defaultAudioQuality = defaultAudioQuality
        self.defaultVideoQuality = defaultVideoQuality
        self.embedMetadata = embedMetadata
        self.embedThumbnail = embedThumbnail
        self.saveLyricsFile = saveLyricsFile
        self.cookieBrowser = cookieBrowser
        self.proxyMode = proxyMode
        self.manualProxyURL = manualProxyURL
        self.maxConcurrentDownloads = maxConcurrentDownloads
        self.filenameTemplate = filenameTemplate
        self.language = language
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppSettings.default
        outputDirectoryPath = (try? c.decode(String.self, forKey: .outputDirectoryPath)) ?? d.outputDirectoryPath
        defaultFormat = (try? c.decode(MediaFormat.self, forKey: .defaultFormat)) ?? d.defaultFormat
        defaultAudioQuality = (try? c.decode(AudioQuality.self, forKey: .defaultAudioQuality)) ?? d.defaultAudioQuality
        defaultVideoQuality = (try? c.decode(VideoQuality.self, forKey: .defaultVideoQuality)) ?? d.defaultVideoQuality
        embedMetadata = (try? c.decode(Bool.self, forKey: .embedMetadata)) ?? d.embedMetadata
        embedThumbnail = (try? c.decode(Bool.self, forKey: .embedThumbnail)) ?? d.embedThumbnail
        saveLyricsFile = (try? c.decode(Bool.self, forKey: .saveLyricsFile)) ?? d.saveLyricsFile
        cookieBrowser = (try? c.decode(CookieBrowser.self, forKey: .cookieBrowser)) ?? d.cookieBrowser
        proxyMode = (try? c.decode(ProxyMode.self, forKey: .proxyMode)) ?? d.proxyMode
        manualProxyURL = (try? c.decode(String.self, forKey: .manualProxyURL)) ?? d.manualProxyURL
        maxConcurrentDownloads = (try? c.decode(Int.self, forKey: .maxConcurrentDownloads)) ?? d.maxConcurrentDownloads
        filenameTemplate = (try? c.decode(String.self, forKey: .filenameTemplate)) ?? d.filenameTemplate
        language = (try? c.decode(AppLanguage.self, forKey: .language)) ?? d.language
    }
}

// MARK: - Song Search

enum SearchSource: String, CaseIterable, Identifiable, Codable {
    case youtube = "YouTube"
    case bilibili = "B站"
    case soundcloud = "SoundCloud"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .youtube: return "YouTube"
        case .bilibili: return L10n.t("B站", "Bilibili")
        case .soundcloud: return "SoundCloud"
        }
    }
}

struct SearchResultItem: Identifiable, Equatable, Hashable {
    let id: String
    let title: String
    let uploader: String
    let duration: Double?
    let thumbnailURL: String?
    let url: String
    let source: SearchSource
}

// MARK: - Parsed Metadata & Playlist

struct PlaylistEntry: Identifiable, Hashable {
    let id: String
    let index: Int
    let title: String
    let url: String
    let uploader: String?
    let duration: Double?
    let thumbnailURL: String?
    var isSelected: Bool = true
}

struct MediaMetadata: Identifiable, Equatable {
    let id: String
    let originalURL: String
    let title: String
    let uploader: String
    let duration: Double?
    let thumbnailURL: String?
    let webpageURL: String
    let extractor: String
    let isPlaylist: Bool
    var playlistEntries: [PlaylistEntry]
}

// MARK: - Trim Range

struct ClipRange: Codable, Equatable {
    var startSeconds: Double
    var endSeconds: Double

    var duration: Double {
        max(0, endSeconds - startSeconds)
    }

    var ytDlpSectionArg: String {
        "*\(TimeFormatting.formatHMS(startSeconds))-\(TimeFormatting.formatHMS(endSeconds))"
    }

    var displayRange: String {
        "\(TimeFormatting.formatCompact(startSeconds)) – \(TimeFormatting.formatCompact(endSeconds))"
    }
}

// MARK: - Download Task

enum DownloadStatus: String, Codable, Equatable {
    case queued
    case preparing
    case downloading
    case converting
    case completed
    case failed
    case cancelled

    var displayName: String {
        switch self {
        case .queued: return L10n.t("排队中", "Queued")
        case .preparing: return L10n.t("解析中", "Preparing")
        case .downloading: return L10n.t("下载中", "Downloading")
        case .converting: return L10n.t("转码与封包中", "Converting")
        case .completed: return L10n.t("已完成", "Completed")
        case .failed: return L10n.t("失败", "Failed")
        case .cancelled: return L10n.t("已取消", "Cancelled")
        }
    }

    var isActive: Bool {
        self == .preparing || self == .downloading || self == .converting
    }

    var isFinished: Bool {
        self == .completed || self == .failed || self == .cancelled
    }
}

struct DownloadRequest: Codable, Equatable {
    let url: String
    let titleHint: String?
    let uploaderHint: String?
    let thumbnailURL: String?
    let durationHint: Double?
    let format: MediaFormat
    let audioQuality: AudioQuality
    let videoQuality: VideoQuality
    let clipRange: ClipRange?
    let outputDirectoryPath: String
    let customFileName: String?
    let embedMetadata: Bool
    let embedThumbnail: Bool
    var enableFadeInOut: Bool = false
    var saveLyricsFile: Bool = false
}

struct DownloadTaskItem: Identifiable, Equatable {
    let id: UUID
    let request: DownloadRequest
    var title: String
    var uploader: String
    var thumbnailURL: String?
    var status: DownloadStatus
    var progress: Double // 0.0 ... 1.0
    var statusDetail: String
    var speedText: String
    var etaText: String
    var outputFilePath: String?
    var errorMessage: String?
    var usedProxy: String?
    var logLines: [String]
    let createdAt: Date
    var completedAt: Date?

    init(request: DownloadRequest) {
        self.id = UUID()
        self.request = request
        self.title = request.titleHint?.isEmpty == false ? request.titleHint! : request.url
        self.uploader = request.uploaderHint ?? ""
        self.thumbnailURL = request.thumbnailURL
        self.status = .queued
        self.progress = 0
        self.statusDetail = L10n.t("等待开始...", "Waiting to start...")
        self.speedText = ""
        self.etaText = ""
        self.outputFilePath = nil
        self.errorMessage = nil
        self.usedProxy = nil
        self.logLines = []
        self.createdAt = Date()
        self.completedAt = nil
    }
}

// MARK: - Download History & Imported Local Library

struct HistoryItem: Identifiable, Codable, Equatable {
    let id: UUID
    let title: String
    let uploader: String
    let sourceURL: String
    let thumbnailURL: String?
    let filePath: String
    let format: MediaFormat
    let durationSeconds: Double?
    let fileSizeBytes: Int64?
    let clipRange: ClipRange?
    let downloadedAt: Date

    var fileExists: Bool {
        FileManager.default.fileExists(atPath: filePath)
    }

    var fileURL: URL {
        URL(fileURLWithPath: filePath)
    }

    var isLocalImport: Bool {
        sourceURL.isEmpty || sourceURL.hasPrefix("local://")
    }
}

// MARK: - Tool Environment

struct ToolStatus: Equatable {
    let name: String
    let path: String?
    let version: String?
    var bundled: Bool = false

    var isAvailable: Bool { path != nil }
}

struct EnvironmentInfo: Equatable {
    var ytDlp: ToolStatus
    var ffmpeg: ToolStatus
    var ffprobe: ToolStatus
    var deno: ToolStatus
    var brew: ToolStatus

    static let empty = EnvironmentInfo(
        ytDlp: ToolStatus(name: "yt-dlp", path: nil, version: nil),
        ffmpeg: ToolStatus(name: "ffmpeg", path: nil, version: nil),
        ffprobe: ToolStatus(name: "ffprobe", path: nil, version: nil),
        deno: ToolStatus(name: "deno", path: nil, version: nil),
        brew: ToolStatus(name: "brew", path: nil, version: nil)
    )

    var isReady: Bool {
        ytDlp.isAvailable && ffmpeg.isAvailable
    }
}

// MARK: - Formatting Utilities

enum TimeFormatting {
    static func formatHMS(_ totalSeconds: Double) -> String {
        let clamped = max(0, totalSeconds)
        let whole = Int(clamped.rounded(.down))
        let hours = whole / 3600
        let minutes = (whole % 3600) / 60
        let seconds = whole % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }

    static func formatCompact(_ totalSeconds: Double) -> String {
        guard totalSeconds.isFinite, totalSeconds >= 0 else { return "00:00" }
        let whole = Int(totalSeconds.rounded(.down))
        let hours = whole / 3600
        let minutes = (whole % 3600) / 60
        let seconds = whole % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }

    static func parseTimecode(_ raw: String) -> Double? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let direct = Double(trimmed), direct >= 0 {
            return direct
        }
        let parts = trimmed.split(separator: ":").map(String.init)
        switch parts.count {
        case 2:
            guard let m = Double(parts[0]), let s = Double(parts[1]), m >= 0, s >= 0 else { return nil }
            return m * 60 + s
        case 3:
            guard let h = Double(parts[0]), let m = Double(parts[1]), let s = Double(parts[2]), h >= 0, m >= 0, s >= 0 else { return nil }
            return h * 3600 + m * 60 + s
        default:
            return nil
        }
    }

    static func formatFileSize(_ bytes: Int64?) -> String {
        guard let bytes, bytes > 0 else { return "—" }
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
}
