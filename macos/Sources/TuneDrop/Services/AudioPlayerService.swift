import Foundation
import AVFoundation
import AppKit

struct PlayingTrack: Equatable {
    let filePath: String
    let title: String
    let subtitle: String
    let formatLabel: String
    let thumbnailURL: String?

    var fileURL: URL {
        URL(fileURLWithPath: filePath)
    }
}

@MainActor
final class AudioPlayerService: ObservableObject {
    @Published var currentTrack: PlayingTrack?
    @Published var embeddedArtwork: NSImage?
    @Published var isPlaying: Bool = false
    @Published var isBuffering: Bool = false
    @Published var currentTime: Double = 0
    @Published var duration: Double = 0
    @Published var volume: Float = 0.85 {
        didSet {
            if !isMuted {
                player?.volume = volume
            }
        }
    }
    @Published var isMuted: Bool = false {
        didSet {
            player?.isMuted = isMuted
        }
    }
    @Published var playbackError: String?

    /// Invoked on MainActor when the current item reaches the end of playback (used for repeat/sequence/shuffle auto-advance)
    var onTrackEnded: (() -> Void)? = nil

    private var player: AVPlayer?
    private var timeObserverToken: Any?
    private var endObserver: NSObjectProtocol?
    private var statusObservation: NSKeyValueObservation?
    private var timeControlObservation: NSKeyValueObservation?
    private var isScrubbing: Bool = false

    deinit {
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
    }

    func play(track: PlayingTrack) {
        playbackError = nil

        // Toggle if already loaded
        if currentTrack?.filePath == track.filePath, player != nil {
            togglePlayPause()
            return
        }

        guard FileManager.default.fileExists(atPath: track.filePath) else {
            playbackError = L10n.t("找不到音频文件，可能已被移动或删除。", "Audio file not found — it may have been moved or deleted.")
            return
        }

        teardownPlayer()

        let url = track.fileURL
        let asset = AVURLAsset(url: url)
        let item = AVPlayerItem(asset: asset)
        let newPlayer = AVPlayer(playerItem: item)
        newPlayer.volume = volume
        newPlayer.isMuted = isMuted

        self.player = newPlayer
        self.currentTrack = track
        self.embeddedArtwork = nil
        self.currentTime = 0
        self.duration = 0

        let interval = CMTime(seconds: 0.1, preferredTimescale: CMTimeScale(NSEC_PER_SEC))
        self.timeObserverToken = newPlayer.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor [weak self] in
                guard let self, !self.isScrubbing else { return }
                let sec = time.seconds
                if sec.isFinite && sec >= 0 {
                    self.currentTime = sec
                }
                if let itemDur = self.player?.currentItem?.duration.seconds,
                   itemDur.isFinite && itemDur > 0 {
                    self.duration = itemDur
                }
            }
        }

        self.endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isPlaying = false
                self.player?.seek(to: .zero)
                self.currentTime = 0
                self.onTrackEnded?()
            }
        }

        // Load duration and embedded artwork asynchronously
        Task { [weak self] in
            if let loadedDuration = try? await asset.load(.duration),
               loadedDuration.seconds.isFinite && loadedDuration.seconds > 0 {
                await MainActor.run {
                    if self?.currentTrack?.filePath == track.filePath {
                        self?.duration = loadedDuration.seconds
                    }
                }
            }
            if let metadata = try? await asset.load(.commonMetadata) {
                for metaItem in metadata where metaItem.commonKey == .commonKeyArtwork {
                    if let data = try? await metaItem.load(.dataValue),
                       let image = NSImage(data: data) {
                        await MainActor.run {
                            if self?.currentTrack?.filePath == track.filePath {
                                self?.embeddedArtwork = image
                            }
                        }
                        break
                    }
                }
            }
        }

        newPlayer.play()
        self.isPlaying = true
    }

    /// Streams an online preview audio URL directly (with custom HTTP headers such as Bilibili Referer)
    func playRemoteStream(streamURL: URL, headers: [String: String], track: PlayingTrack, expectedDuration: Double? = nil) {
        playbackError = nil

        if currentTrack?.filePath == track.filePath, player != nil {
            togglePlayPause()
            return
        }

        teardownPlayer()

        let options: [String: Any] = headers.isEmpty ? [:] : ["AVURLAssetHTTPHeaderFieldsKey": headers]
        let asset = AVURLAsset(url: streamURL, options: options)
        let item = AVPlayerItem(asset: asset)
        item.preferredForwardBufferDuration = 1.5
        let newPlayer = AVPlayer(playerItem: item)
        newPlayer.automaticallyWaitsToMinimizeStalling = false
        newPlayer.volume = volume
        newPlayer.isMuted = isMuted

        self.player = newPlayer
        self.currentTrack = track
        self.embeddedArtwork = nil
        self.currentTime = 0
        self.duration = expectedDuration ?? 0
        self.isBuffering = true

        self.statusObservation = item.observe(\.status, options: [.new]) { [weak self] observedItem, _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if observedItem.status == .failed {
                    self.isPlaying = false
                    self.isBuffering = false
                    self.playbackError = L10n.t("试听流加载失败，请重试或换一首", "Preview stream failed to load — please retry or pick another track.")
                }
            }
        }

        self.timeControlObservation = newPlayer.observe(\.timeControlStatus, options: [.new, .initial]) { [weak self] observedPlayer, _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                switch observedPlayer.timeControlStatus {
                case .waitingToPlayAtSpecifiedRate:
                    self.isBuffering = true
                case .playing:
                    self.isBuffering = false
                case .paused:
                    self.isBuffering = false
                @unknown default:
                    break
                }
            }
        }

        let interval = CMTime(seconds: 0.1, preferredTimescale: CMTimeScale(NSEC_PER_SEC))
        self.timeObserverToken = newPlayer.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor [weak self] in
                guard let self, !self.isScrubbing else { return }
                let sec = time.seconds
                if sec.isFinite && sec >= 0 {
                    self.currentTime = sec
                    if sec > 0.05 {
                        self.isBuffering = false
                    }
                }
                if let itemDur = self.player?.currentItem?.duration.seconds,
                   itemDur.isFinite && itemDur > 0 {
                    self.duration = itemDur
                }
            }
        }

        self.endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isPlaying = false
                self.isBuffering = false
                self.player?.seek(to: .zero)
                self.currentTime = 0
                self.onTrackEnded?()
            }
        }

        newPlayer.playImmediately(atRate: 1.0)
        self.isPlaying = true
    }

    func togglePlayPause() {
        guard let player else { return }
        if isPlaying {
            player.pause()
            isPlaying = false
        } else {
            if duration > 0 && currentTime >= duration - 0.15 {
                player.seek(to: .zero)
                currentTime = 0
            }
            player.play()
            isPlaying = true
        }
    }

    func beginScrubbing() {
        isScrubbing = true
    }

    func seek(to seconds: Double, endScrubbing: Bool = false) {
        guard let player else { return }
        let clamped = max(0, min(seconds, duration > 0 ? duration : seconds))
        currentTime = clamped
        let cmTime = CMTime(seconds: clamped, preferredTimescale: 600)
        player.seek(to: cmTime, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
            if endScrubbing {
                Task { @MainActor [weak self] in
                    self?.isScrubbing = false
                }
            }
        }
        if !endScrubbing {
            // Keep isScrubbing as-is while dragging
        }
    }

    func skip(by delta: Double) {
        guard player != nil else { return }
        seek(to: currentTime + delta, endScrubbing: false)
    }

    func stopAndClose() {
        teardownPlayer()
        currentTrack = nil
        embeddedArtwork = nil
        isPlaying = false
        currentTime = 0
        duration = 0
        playbackError = nil
    }

    func isPlayingFile(_ filePath: String) -> Bool {
        currentTrack?.filePath == filePath && isPlaying
    }

    func isLoadedFile(_ filePath: String) -> Bool {
        currentTrack?.filePath == filePath
    }

    private func teardownPlayer() {
        statusObservation?.invalidate()
        statusObservation = nil
        timeControlObservation?.invalidate()
        timeControlObservation = nil
        if let token = timeObserverToken, let player {
            player.removeTimeObserver(token)
        }
        timeObserverToken = nil
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
        endObserver = nil
        isBuffering = false
        player?.pause()
        player = nil
    }
}
