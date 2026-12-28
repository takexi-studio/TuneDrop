import Foundation

struct PreviewStreamInfo {
    let streamURL: URL
    let headers: [String: String]
    let duration: Double?
}

actor SearchService {
    static let shared = SearchService()

    private let session: URLSession
    private var cachedBiliCookie: String?
    private var previewCache: [String: (info: PreviewStreamInfo, cachedAt: Date)] = [:]

    private static let browserUA = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 18
        self.session = URLSession(configuration: config)
    }

    // MARK: - Public Search Entry

    func search(
        query: String,
        source: SearchSource,
        limit: Int = 8,
        settings: AppSettings,
        envInfo: EnvironmentInfo
    ) async throws -> [SearchResultItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        switch source {
        case .bilibili:
            return try await searchBilibili(query: trimmed, limit: limit)
        case .youtube:
            return try await searchYtDlpPrefix(prefix: "ytsearch", source: .youtube, query: trimmed, limit: limit, settings: settings, envInfo: envInfo)
        case .soundcloud:
            return try await searchYtDlpPrefix(prefix: "scsearch", source: .soundcloud, query: trimmed, limit: limit, settings: settings, envInfo: envInfo)
        }
    }

    // MARK: - Online Audio Stream Preview Resolution (0.4s direct Bilibili API + fast onedir yt-dlp)

    func resolvePreviewStream(
        url: String,
        settings: AppSettings,
        envInfo: EnvironmentInfo
    ) async throws -> PreviewStreamInfo {
        if let cached = previewCache[url], Date().timeIntervalSince(cached.cachedAt) < 600 {
            return cached.info
        }

        let isBili = url.lowercased().contains("bilibili.com") || url.lowercased().contains("b23.tv")

        // Fast direct Bilibili HTML5 progressive MP4 preview (~0.4s, plays natively in AVPlayer!)
        if isBili, let fastInfo = await resolveBilibiliPreviewFast(url: url) {
            previewCache[url] = (fastInfo, Date())
            return fastInfo
        }

        guard let ytDlpPath = envInfo.ytDlp.path ?? EnvironmentService.locateExecutable("yt-dlp") else {
            throw YtDlpError.toolNotFound("yt-dlp")
        }

        let primaryProxy = isBili
            ? nil
            : ProxyService.resolvePrimaryProxy(mode: settings.proxyMode, manualURL: settings.manualProxyURL)

        let resolved: PreviewStreamInfo
        do {
            resolved = try await runStreamResolve(ytDlpPath: ytDlpPath, url: url, proxy: primaryProxy, cookieBrowser: settings.cookieBrowser)
        } catch {
            if !isBili,
               settings.proxyMode == .directWithFallback,
               let fallback = ProxyService.detectSystemProxy().preferredURL,
               !fallback.isEmpty {
                resolved = try await runStreamResolve(ytDlpPath: ytDlpPath, url: url, proxy: fallback, cookieBrowser: settings.cookieBrowser)
            } else {
                throw error
            }
        }
        previewCache[url] = (resolved, Date())
        return resolved
    }

    private func resolveBilibiliPreviewFast(url: String) async -> PreviewStreamInfo? {
        guard let bvidRange = url.range(of: #"BV[0-9A-Za-z]{10}"#, options: .regularExpression) else {
            return nil
        }
        let bvid = String(url[bvidRange])
        let cookie = await ensureBilibiliCookie()

        // Step 1: Fetch cid + duration
        guard let viewURL = URL(string: "https://api.bilibili.com/x/web-interface/view?bvid=\(bvid)") else {
            return nil
        }
        var viewReq = URLRequest(url: viewURL)
        viewReq.setValue(Self.browserUA, forHTTPHeaderField: "User-Agent")
        viewReq.setValue("https://www.bilibili.com/", forHTTPHeaderField: "Referer")
        viewReq.setValue(cookie, forHTTPHeaderField: "Cookie")

        guard let (viewData, viewResp) = try? await session.data(for: viewReq),
              (viewResp as? HTTPURLResponse)?.statusCode == 200,
              let viewRoot = try? JSONSerialization.jsonObject(with: viewData) as? [String: Any],
              let viewObj = viewRoot["data"] as? [String: Any],
              let cid = viewObj["cid"] as? Int else {
            return nil
        }
        let duration = (viewObj["duration"] as? Double) ?? (viewObj["duration"] as? Int).map(Double.init)

        // Step 2: Fetch lightweight progressive MP4 stream (qn=16 ~4MB, instant AVPlayer start, full AAC audio!)
        for qn in [16, 32] {
            guard let playURL = URL(string: "https://api.bilibili.com/x/player/playurl?bvid=\(bvid)&cid=\(cid)&qn=\(qn)&fnval=1&platform=html5") else {
                continue
            }
            var playReq = URLRequest(url: playURL)
            playReq.setValue(Self.browserUA, forHTTPHeaderField: "User-Agent")
            playReq.setValue("https://www.bilibili.com/video/\(bvid)", forHTTPHeaderField: "Referer")
            playReq.setValue(cookie, forHTTPHeaderField: "Cookie")

            if let (playData, playResp) = try? await session.data(for: playReq),
               (playResp as? HTTPURLResponse)?.statusCode == 200,
               let playRoot = try? JSONSerialization.jsonObject(with: playData) as? [String: Any],
               let playObj = playRoot["data"] as? [String: Any],
               let durls = playObj["durl"] as? [[String: Any]],
               let firstURLStr = durls.first?["url"] as? String,
               let streamURL = URL(string: firstURLStr) {
                return PreviewStreamInfo(
                    streamURL: streamURL,
                    headers: [
                        "Referer": "https://www.bilibili.com/video/\(bvid)",
                        "User-Agent": Self.browserUA
                    ],
                    duration: duration
                )
            }
        }
        return nil
    }

    private func runStreamResolve(
        ytDlpPath: String,
        url: String,
        proxy: String?,
        cookieBrowser: CookieBrowser
    ) async throws -> PreviewStreamInfo {
        let lower = url.lowercased()
        // Pick AVPlayer-friendly progressive streams first (avoids fragmented DASH -11828 stall!)
        let formatSelector: String
        if lower.contains("youtube.com") || lower.contains("youtu.be") {
            formatSelector = "18/b[ext=mp4]/ba[ext=m4a]/ba/b"
        } else if lower.contains("soundcloud.com") {
            formatSelector = "ba[protocol=http]/ba[protocol=https]/ba[ext=mp3]/ba[ext=m4a]/ba/b"
        } else {
            formatSelector = "b[ext=mp4]/ba[ext=m4a]/ba[acodec^=mp4a]/ba/b"
        }

        var args: [String] = [
            "--no-playlist",
            "--no-warnings",
            "--socket-timeout", "15",
            "-f", formatSelector,
            "-j"
        ]
        if cookieBrowser != .none {
            args.append(contentsOf: ["--cookies-from-browser", cookieBrowser.rawValue])
        }
        if let proxy {
            args.append(contentsOf: ["--proxy", proxy])
        }
        args.append(url)

        let (code, stdout, stderr) = try await runCaptured(executable: ytDlpPath, arguments: args)
        guard code == 0,
              let data = stdout.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rawStream = json["url"] as? String,
              let streamURL = URL(string: rawStream) else {
            throw YtDlpError.parseFailed(YtDlpService.extractMeaningfulError(from: stderr.isEmpty ? stdout : stderr))
        }

        var headers: [String: String] = [:]
        if let rawHeaders = json["http_headers"] as? [String: String] {
            headers = rawHeaders
        }
        if lower.contains("bilibili.com") && headers["Referer"] == nil {
            headers["Referer"] = url
        }
        let dur = (json["duration"] as? Double) ?? (json["duration"] as? Int).map(Double.init)

        return PreviewStreamInfo(streamURL: streamURL, headers: headers, duration: dur)
    }

    // MARK: - Bilibili Direct Fast Search (~0.8s, zero proxy required)

    private func ensureBilibiliCookie() async -> String {
        if let cached = cachedBiliCookie, !cached.isEmpty {
            return cached
        }
        var req = URLRequest(url: URL(string: "https://www.bilibili.com/")!)
        req.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36", forHTTPHeaderField: "User-Agent")
        if let (_, resp) = try? await session.data(for: req),
           let httpResp = resp as? HTTPURLResponse,
           let headers = httpResp.allHeaderFields as? [String: String] {
            let cookies = HTTPCookie.cookies(withResponseHeaderFields: headers, for: URL(string: "https://www.bilibili.com/")!)
            if !cookies.isEmpty {
                let headerVal = cookies.map { "\($0.name)=\($0.value)" }.joined(separator: "; ")
                cachedBiliCookie = headerVal
                return headerVal
            }
        }
        return "buvid3=TUNEDROP-SEARCH-001infoc"
    }

    private func searchBilibili(query: String, limit: Int) async throws -> [SearchResultItem] {
        let cookie = await ensureBilibiliCookie()
        var comps = URLComponents(string: "https://api.bilibili.com/x/web-interface/search/type")!
        comps.queryItems = [
            URLQueryItem(name: "search_type", value: "video"),
            URLQueryItem(name: "keyword", value: query),
            URLQueryItem(name: "page", value: "1"),
            URLQueryItem(name: "page_size", value: "\(max(limit, 8))")
        ]
        guard let url = comps.url else { return [] }

        var req = URLRequest(url: url)
        req.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36", forHTTPHeaderField: "User-Agent")
        req.setValue("https://search.bilibili.com/", forHTTPHeaderField: "Referer")
        req.setValue(cookie, forHTTPHeaderField: "Cookie")

        let (data, resp) = try await session.data(for: req)
        guard (resp as? HTTPURLResponse)?.statusCode == 200,
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let dataObj = root["data"] as? [String: Any],
              let rawItems = dataObj["result"] as? [[String: Any]] else {
            throw YtDlpError.parseFailed(L10n.t("B 站搜索接口暂时不可用，可切换到 YouTube 搜索。", "Bilibili search is temporarily unavailable. Try switching to YouTube."))
        }

        var results: [SearchResultItem] = []
        for item in rawItems.prefix(limit) {
            guard let bvid = item["bvid"] as? String, !bvid.isEmpty else { continue }
            let rawTitle = (item["title"] as? String) ?? L10n.t("未命名视频", "Untitled Video")
            let cleanTitle = Self.stripHTML(rawTitle)
            let author = (item["author"] as? String) ?? ""
            let durStr = (item["duration"] as? String) ?? ""
            let dur = Self.parseBiliDuration(durStr)
            var pic = (item["pic"] as? String) ?? ""
            if pic.hasPrefix("//") {
                pic = "https:" + pic
            } else if pic.lowercased().hasPrefix("http://") {
                pic = "https://" + pic.dropFirst("http://".count)
            }

            results.append(SearchResultItem(
                id: "bili-\(bvid)",
                title: cleanTitle,
                uploader: author,
                duration: dur,
                thumbnailURL: pic.isEmpty ? nil : pic,
                url: "https://www.bilibili.com/video/\(bvid)",
                source: .bilibili
            ))
        }
        return results
    }

    // MARK: - YouTube & SoundCloud Search via yt-dlp

    private func searchYtDlpPrefix(
        prefix: String,
        source: SearchSource,
        query: String,
        limit: Int,
        settings: AppSettings,
        envInfo: EnvironmentInfo
    ) async throws -> [SearchResultItem] {
        guard let ytDlpPath = envInfo.ytDlp.path ?? EnvironmentService.locateExecutable("yt-dlp") else {
            throw YtDlpError.toolNotFound("yt-dlp")
        }

        let primaryProxy = ProxyService.resolvePrimaryProxy(mode: settings.proxyMode, manualURL: settings.manualProxyURL)

        do {
            return try await runYtDlpSearch(
                ytDlpPath: ytDlpPath,
                prefix: prefix,
                source: source,
                query: query,
                limit: limit,
                proxy: primaryProxy,
                cookieBrowser: settings.cookieBrowser
            )
        } catch {
            if settings.proxyMode == .directWithFallback,
               let fallback = ProxyService.detectSystemProxy().preferredURL,
               !fallback.isEmpty {
                return try await runYtDlpSearch(
                    ytDlpPath: ytDlpPath,
                    prefix: prefix,
                    source: source,
                    query: query,
                    limit: limit,
                    proxy: fallback,
                    cookieBrowser: settings.cookieBrowser
                )
            }
            throw error
        }
    }

    private func runYtDlpSearch(
        ytDlpPath: String,
        prefix: String,
        source: SearchSource,
        query: String,
        limit: Int,
        proxy: String?,
        cookieBrowser: CookieBrowser
    ) async throws -> [SearchResultItem] {
        var args: [String] = [
            "--dump-single-json",
            "--flat-playlist",
            "--no-warnings",
            "--socket-timeout", "18"
        ]
        if cookieBrowser != .none {
            args.append(contentsOf: ["--cookies-from-browser", cookieBrowser.rawValue])
        }
        if let proxy {
            args.append(contentsOf: ["--proxy", proxy])
        }
        args.append("\(prefix)\(limit):\(query)")

        let (code, stdout, stderr) = try await runCaptured(executable: ytDlpPath, arguments: args)
        guard code == 0,
              let data = stdout.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let entries = json["entries"] as? [[String: Any]] else {
            let errMsg = YtDlpService.extractMeaningfulError(from: stderr.isEmpty ? L10n.t("\(source.displayName) 搜索失败，请检查代理或切换到 B 站搜索。", "\(source.displayName) search failed. Check your network/proxy or try another source.") : stderr)
            throw YtDlpError.parseFailed(errMsg)
        }

        var results: [SearchResultItem] = []
        for (idx, entry) in entries.enumerated() {
            let id = (entry["id"] as? String) ?? "\(prefix)-\(idx)"
            let title = (entry["title"] as? String) ?? L10n.t("未命名曲目", "Untitled Track")
            let uploader = (entry["uploader"] as? String)
                ?? (entry["channel"] as? String)
                ?? ""
            let dur = (entry["duration"] as? Double) ?? (entry["duration"] as? Int).map(Double.init)

            var thumb: String? = entry["thumbnail"] as? String
            if thumb == nil, let thumbs = entry["thumbnails"] as? [[String: Any]] {
                thumb = thumbs.reversed().compactMap { $0["url"] as? String }.first(where: { !$0.isEmpty })
            }
            let rawURL = (entry["webpage_url"] as? String) ?? (entry["url"] as? String) ?? ""
            let resolvedURL: String
            if rawURL.hasPrefix("http://") || rawURL.hasPrefix("https://") {
                resolvedURL = rawURL
            } else if source == .youtube {
                resolvedURL = "https://www.youtube.com/watch?v=\(id)"
            } else {
                continue
            }

            results.append(SearchResultItem(
                id: "\(prefix)-\(id)-\(idx)",
                title: title,
                uploader: uploader,
                duration: dur,
                thumbnailURL: thumb,
                url: resolvedURL,
                source: source
            ))
        }
        return results
    }

    // MARK: - Subprocess & Parsing Helpers

    private func runCaptured(executable: String, arguments: [String]) async throws -> (Int32, String, String) {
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
                    continuation.resume(returning: (
                        process.terminationStatus,
                        String(data: outData, encoding: .utf8) ?? "",
                        String(data: errData, encoding: .utf8) ?? ""
                    ))
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private static func stripHTML(_ raw: String) -> String {
        var s = raw.replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
        let entities: [(String, String)] = [
            ("&amp;", "&"), ("&lt;", "<"), ("&gt;", ">"),
            ("&quot;", "\""), ("&#39;", "'"), ("&apos;", "'"), ("&nbsp;", " ")
        ]
        for (k, v) in entities {
            s = s.replacingOccurrences(of: k, with: v)
        }
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func parseBiliDuration(_ raw: String) -> Double? {
        let parts = raw.split(separator: ":").compactMap { Double($0) }
        switch parts.count {
        case 2: return parts[0] * 60 + parts[1]
        case 3: return parts[0] * 3600 + parts[1] * 60 + parts[2]
        default: return nil
        }
    }
}
