import Foundation
import CryptoKit

struct LyricLine: Identifiable, Equatable, Codable {
    let id: Int
    let time: Double
    let text: String
}

struct TrackLyrics: Equatable, Codable {
    let lines: [LyricLine]
    let isSynced: Bool
    let source: String
    let matchedTitle: String
    let matchedArtist: String
}

struct CleanedLyricsQuery: Equatable {
    let track: String
    let artist: String
    let combined: String
}

actor LyricsService {
    static let shared = LyricsService()

    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 15
        self.session = URLSession(configuration: config)
    }

    // MARK: - Public API

    func fetchLyrics(
        filePath: String?,
        title: String,
        artistHint: String,
        duration: Double?
    ) async -> TrackLyrics? {
        // 1. Check local sidecar .lrc next to audio file
        if let filePath, let local = loadLocalSidecarLRC(audioPath: filePath, fallbackTitle: title, fallbackArtist: artistHint) {
            return local
        }

        let cleaned = Self.cleanQuery(rawTitle: title, artistHint: artistHint)
        let cacheKey = Self.cacheKey(for: filePath ?? cleaned.combined)

        // 2. Check disk cache
        if let cached = loadCachedLyrics(key: cacheKey) {
            return cached
        }

        // 3. Query LRCLIB & NetEase waterfall
        if let fetched = await searchOnline(query: cleaned, expectedDuration: duration) {
            saveCachedLyrics(fetched, key: cacheKey)
            return fetched
        }

        return nil
    }

    func manualSearch(
        customQuery: String,
        filePath: String?,
        duration: Double?
    ) async -> TrackLyrics? {
        let cleaned = Self.cleanQuery(rawTitle: customQuery, artistHint: "")
        guard !cleaned.combined.isEmpty else { return nil }
        if let fetched = await searchOnline(query: cleaned, expectedDuration: duration) {
            let cacheKey = Self.cacheKey(for: filePath ?? cleaned.combined)
            saveCachedLyrics(fetched, key: cacheKey)
            return fetched
        }
        return nil
    }

    /// Saves matched synced lyrics as a standard UTF-8 `.lrc` file right next to the exported audio file
    func exportSidecarLRC(
        forAudioPath audioPath: String,
        title: String,
        artistHint: String,
        duration: Double?
    ) async -> Bool {
        guard let lyrics = await fetchLyrics(filePath: audioPath, title: title, artistHint: artistHint, duration: duration),
              !lyrics.lines.isEmpty else {
            return false
        }
        let audioURL = URL(fileURLWithPath: audioPath)
        let lrcURL = audioURL.deletingPathExtension().appendingPathExtension("lrc")
        var content = ""
        if !lyrics.matchedTitle.isEmpty { content += "[ti:\(lyrics.matchedTitle)]\n" }
        if !lyrics.matchedArtist.isEmpty { content += "[ar:\(lyrics.matchedArtist)]\n" }
        content += "[by:TuneDrop]\n"
        for line in lyrics.lines {
            let mins = Int(line.time) / 60
            let secs = line.time - Double(mins * 60)
            content += String(format: "[%02d:%05.2f]%@\n", mins, secs, line.text)
        }
        do {
            try content.write(to: lrcURL, atomically: true, encoding: .utf8)
            return true
        } catch {
            return false
        }
    }

    // MARK: - Title Cleaning (strips MV/HD/track numbers cleanly, e.g. "宋冬野 03 鸽子" -> artist "宋冬野", track "鸽子")

    static func cleanQuery(rawTitle: String, artistHint: String) -> CleanedLyricsQuery {
        var s = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)

        // Strip common file extension if leaked
        let exts = [".mp3", ".m4a", ".flac", ".wav", ".mp4", ".webm"]
        for ext in exts where s.lowercased().hasSuffix(ext) {
            s = String(s.dropLast(ext.count))
        }

        // Remove bracketed noise: [Official MV], (Live), 【高清】, （完整版）, etc.
        let bracketPatterns = [
            #"\[[^\]]*\]"#,
            #"\([^\)]*(?:official|mv|video|audio|lyric|live|hd|4k|hq|remaster|ver|version|feat|ft\.|完整|高清|无损|官方|现场|纯享|动态歌词|歌词)[^\)]*\)"#,
            #"【[^】]*】"#,
            #"（[^）]*）"#,
            #"\b(?:official\s+(?:music\s+)?video|official\s+audio|official\s+mv|lyric\s+video|music\s+video|mv|4k|hd|hq)\b"#
        ]
        for pat in bracketPatterns {
            if let regex = try? NSRegularExpression(pattern: pat, options: [.caseInsensitive]) {
                s = regex.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: " ")
            }
        }

        // Collapse whitespace
        s = s.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        var parsedArtist = ""
        var parsedTrack = s

        // Case A: "Artist - Title" / "Artist – Title" / "Artist — Title"
        for sep in [" - ", " – ", " — ", "｜", " | "] {
            if let range = s.range(of: sep) {
                let left = String(s[..<range.lowerBound]).trimmingCharacters(in: .whitespaces)
                let right = String(s[range.upperBound...]).trimmingCharacters(in: .whitespaces)
                if !left.isEmpty && !right.isEmpty {
                    parsedArtist = left
                    parsedTrack = stripLeadingTrackNumber(right)
                    break
                }
            }
        }

        // Case B: "宋冬野 03 鸽子" or "Artist 01. Track"
        if parsedArtist.isEmpty,
           let regex = try? NSRegularExpression(pattern: #"^(.+?)\s+\d{1,2}[\s._-]+\s*(.+)$"#),
           let match = regex.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)),
           let r1 = Range(match.range(at: 1), in: s),
           let r2 = Range(match.range(at: 2), in: s) {
            let left = String(s[r1]).trimmingCharacters(in: .whitespaces)
            let right = String(s[r2]).trimmingCharacters(in: .whitespaces)
            if !left.isEmpty && !right.isEmpty {
                parsedArtist = left
                parsedTrack = right
            }
        }

        if parsedArtist.isEmpty {
            parsedTrack = stripLeadingTrackNumber(s)
            // Use artist hint if it doesn't look like a generic format label
            let hint = artistHint.trimmingCharacters(in: .whitespacesAndNewlines)
            let genericHints: Set<String> = ["MP3", "M4A", "FLAC", "WAV", "MP4", "FLAC 无损", "WAV 无损", "MP4 原视频"]
            if !hint.isEmpty && !genericHints.contains(hint) && !hint.lowercased().contains("topic") {
                parsedArtist = hint
            } else if hint.lowercased().hasSuffix(" - topic") {
                parsedArtist = String(hint.dropLast(" - topic".count)).trimmingCharacters(in: .whitespaces)
            }
        }

        let combined = [parsedArtist, parsedTrack].filter { !$0.isEmpty }.joined(separator: " ")
        return CleanedLyricsQuery(track: parsedTrack, artist: parsedArtist, combined: combined)
    }

    private static func stripLeadingTrackNumber(_ s: String) -> String {
        s.replacingOccurrences(of: #"^\d{1,2}[\s._-]+"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    // MARK: - Online Waterfall (LRCLIB -> NetEase Cloud Music Public Fallback)

    private func searchOnline(query: CleanedLyricsQuery, expectedDuration: Double?) async -> TrackLyrics? {
        // Prefer NetEase first if query contains CJK characters (higher simplified Chinese accuracy),
        // falling back seamlessly to LRCLIB — and vice versa for non-CJK tracks!
        let hasCJK = query.combined.range(of: #"[\u4E00-\u9FFF]"#, options: .regularExpression) != nil

        if hasCJK {
            if let netease = await fetchFromNetEase(query: query, expectedDuration: expectedDuration), netease.isSynced {
                return netease
            }
            if let lrclib = await fetchFromLRCLIB(query: query, expectedDuration: expectedDuration) {
                return lrclib
            }
        } else {
            if let lrclib = await fetchFromLRCLIB(query: query, expectedDuration: expectedDuration), lrclib.isSynced {
                return lrclib
            }
            if let netease = await fetchFromNetEase(query: query, expectedDuration: expectedDuration) {
                return netease
            }
            if let lrclibPlain = await fetchFromLRCLIB(query: query, expectedDuration: expectedDuration) {
                return lrclibPlain
            }
        }
        return nil
    }

    // MARK: - LRCLIB API

    private struct LRCLibItem: Decodable {
        let trackName: String?
        let artistName: String?
        let duration: Double?
        let syncedLyrics: String?
        let plainLyrics: String?
    }

    private func fetchFromLRCLIB(query: CleanedLyricsQuery, expectedDuration: Double?) async -> TrackLyrics? {
        var urls: [URL] = []
        if !query.track.isEmpty && !query.artist.isEmpty {
            var comps = URLComponents(string: "https://lrclib.net/api/search")!
            comps.queryItems = [
                URLQueryItem(name: "track_name", value: query.track),
                URLQueryItem(name: "artist_name", value: query.artist)
            ]
            if let u = comps.url { urls.append(u) }
        }
        if !query.combined.isEmpty {
            var comps = URLComponents(string: "https://lrclib.net/api/search")!
            comps.queryItems = [URLQueryItem(name: "q", value: query.combined)]
            if let u = comps.url { urls.append(u) }
        }

        for url in urls {
            var req = URLRequest(url: url)
            req.setValue("TuneDrop/2.1 (https://tunedrop.app)", forHTTPHeaderField: "User-Agent")
            guard let (data, resp) = try? await session.data(for: req),
                  (resp as? HTTPURLResponse)?.statusCode == 200,
                  let items = try? JSONDecoder().decode([LRCLibItem].self, from: data),
                  !items.isEmpty else {
                continue
            }

            // Pick best candidate: prefer syncedLyrics + closest duration
            let sorted = items.sorted { a, b in
                let aSynced = !(a.syncedLyrics ?? "").isEmpty
                let bSynced = !(b.syncedLyrics ?? "").isEmpty
                if aSynced != bSynced { return aSynced }
                if let target = expectedDuration, target > 10 {
                    let da = abs((a.duration ?? target) - target)
                    let db = abs((b.duration ?? target) - target)
                    return da < db
                }
                return false
            }

            for best in sorted {
                if let synced = best.syncedLyrics, !synced.isEmpty {
                    let parsed = Self.parseLRC(synced)
                    if !parsed.isEmpty {
                        return TrackLyrics(
                            lines: parsed,
                            isSynced: true,
                            source: "LRCLIB",
                            matchedTitle: best.trackName ?? query.track,
                            matchedArtist: best.artistName ?? query.artist
                        )
                    }
                }
            }

            if let plainBest = sorted.first(where: { !($0.plainLyrics ?? "").isEmpty }),
               let plain = plainBest.plainLyrics {
                let lines = plain
                    .components(separatedBy: .newlines)
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                    .filter { !$0.isEmpty }
                    .enumerated()
                    .map { LyricLine(id: $0.offset, time: Double($0.offset) * 3.0, text: $0.element) }
                if !lines.isEmpty {
                    return TrackLyrics(
                        lines: lines,
                        isSynced: false,
                        source: "LRCLIB",
                        matchedTitle: plainBest.trackName ?? query.track,
                        matchedArtist: plainBest.artistName ?? query.artist
                    )
                }
            }
        }
        return nil
    }

    // MARK: - NetEase Public Lyrics Fallback (Great for Chinese Songs)

    private struct NetEaseSearchResp: Decodable {
        struct Result: Decodable {
            struct Artist: Decodable { let name: String? }
            struct Song: Decodable {
                let id: Int
                let name: String?
                let duration: Double?
                let artists: [Artist]?
            }
            let songs: [Song]?
        }
        let result: Result?
    }

    private struct NetEaseLyricResp: Decodable {
        struct LrcObj: Decodable { let lyric: String? }
        let lrc: LrcObj?
    }

    private func fetchFromNetEase(query: CleanedLyricsQuery, expectedDuration: Double?) async -> TrackLyrics? {
        guard !query.combined.isEmpty else { return nil }
        var comps = URLComponents(string: "https://music.163.com/api/search/get/web")!
        comps.queryItems = [
            URLQueryItem(name: "s", value: query.combined),
            URLQueryItem(name: "type", value: "1"),
            URLQueryItem(name: "limit", value: "5")
        ]
        guard let searchURL = comps.url else { return nil }

        var req = URLRequest(url: searchURL)
        req.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)", forHTTPHeaderField: "User-Agent")
        req.setValue("https://music.163.com/", forHTTPHeaderField: "Referer")

        guard let (data, resp) = try? await session.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let decoded = try? JSONDecoder().decode(NetEaseSearchResp.self, from: data),
              let songs = decoded.result?.songs, !songs.isEmpty else {
            return nil
        }

        let sortedSongs = songs.sorted { a, b in
            if let target = expectedDuration, target > 10 {
                let da = abs(((a.duration ?? target * 1000) / 1000.0) - target)
                let db = abs(((b.duration ?? target * 1000) / 1000.0) - target)
                return da < db
            }
            return false
        }

        for song in sortedSongs.prefix(3) {
            guard let lyricURL = URL(string: "https://music.163.com/api/song/lyric?id=\(song.id)&lv=1&tv=-1") else {
                continue
            }
            var lReq = URLRequest(url: lyricURL)
            lReq.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)", forHTTPHeaderField: "User-Agent")
            lReq.setValue("https://music.163.com/", forHTTPHeaderField: "Referer")

            guard let (lData, lResp) = try? await session.data(for: lReq),
                  (lResp as? HTTPURLResponse)?.statusCode == 200,
                  let lDecoded = try? JSONDecoder().decode(NetEaseLyricResp.self, from: lData),
                  let rawLrc = lDecoded.lrc?.lyric, !rawLrc.isEmpty else {
                continue
            }

            let parsed = Self.parseLRC(rawLrc)
            if !parsed.isEmpty {
                let artist = song.artists?.compactMap { $0.name }.joined(separator: " / ") ?? query.artist
                return TrackLyrics(
                    lines: parsed,
                    isSynced: true,
                    source: "LRC",
                    matchedTitle: song.name ?? query.track,
                    matchedArtist: artist
                )
            }
        }
        return nil
    }

    // MARK: - Local Sidecar .lrc & Disk Cache

    private func loadLocalSidecarLRC(audioPath: String, fallbackTitle: String, fallbackArtist: String) -> TrackLyrics? {
        let url = URL(fileURLWithPath: audioPath)
        let lrcURL = url.deletingPathExtension().appendingPathExtension("lrc")
        guard FileManager.default.fileExists(atPath: lrcURL.path),
              let raw = try? String(contentsOf: lrcURL, encoding: .utf8) else {
            return nil
        }
        let parsed = Self.parseLRC(raw)
        guard !parsed.isEmpty else { return nil }
        return TrackLyrics(
            lines: parsed,
            isSynced: true,
            source: "LOCAL",
            matchedTitle: fallbackTitle,
            matchedArtist: fallbackArtist
        )
    }

    private func cacheDirectoryURL() -> URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        let dir = appSupport.appendingPathComponent("TuneDrop/lyrics_cache", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private static func cacheKey(for seed: String) -> String {
        let digest = SHA256.hash(data: Data(seed.utf8))
        return digest.prefix(16).map { String(format: "%02x", $0) }.joined()
    }

    private func loadCachedLyrics(key: String) -> TrackLyrics? {
        let file = cacheDirectoryURL().appendingPathComponent("\(key).json")
        guard let data = try? Data(contentsOf: file),
              let decoded = try? JSONDecoder().decode(TrackLyrics.self, from: data),
              !decoded.lines.isEmpty else {
            return nil
        }
        return decoded
    }

    private func saveCachedLyrics(_ lyrics: TrackLyrics, key: String) {
        let file = cacheDirectoryURL().appendingPathComponent("\(key).json")
        if let data = try? JSONEncoder().encode(lyrics) {
            try? data.write(to: file, options: .atomic)
        }
    }

    // MARK: - LRC Timestamp Parser

    static func parseLRC(_ raw: String) -> [LyricLine] {
        let tagRegex = try? NSRegularExpression(pattern: #"\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]"#)
        guard let tagRegex else { return [] }

        var entries: [(time: Double, text: String)] = []

        for rawLine in raw.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }

            let nsLine = line as NSString
            let matches = tagRegex.matches(in: line, range: NSRange(location: 0, length: nsLine.length))
            guard !matches.isEmpty else { continue }

            var times: [Double] = []
            for m in matches {
                let minStr = nsLine.substring(with: m.range(at: 1))
                let secStr = nsLine.substring(with: m.range(at: 2))
                let msStr = m.range(at: 3).location != NSNotFound ? nsLine.substring(with: m.range(at: 3)) : "0"
                let mins = Double(minStr) ?? 0
                let secs = Double(secStr) ?? 0
                let frac: Double
                switch msStr.count {
                case 1: frac = (Double(msStr) ?? 0) / 10.0
                case 2: frac = (Double(msStr) ?? 0) / 100.0
                default: frac = (Double(msStr) ?? 0) / 1000.0
                }
                times.append(mins * 60.0 + secs + frac)
            }

            let text = tagRegex.stringByReplacingMatches(
                in: line,
                range: NSRange(location: 0, length: nsLine.length),
                withTemplate: ""
            ).trimmingCharacters(in: .whitespacesAndNewlines)

            // Skip empty spacer lines or pure metadata credits at 00:00 if blank
            guard !text.isEmpty else { continue }
            for t in times {
                entries.append((time: t, text: text))
            }
        }

        entries.sort { $0.time < $1.time }
        return entries.enumerated().map { LyricLine(id: $0.offset, time: $0.element.time, text: $0.element.text) }
    }
}
