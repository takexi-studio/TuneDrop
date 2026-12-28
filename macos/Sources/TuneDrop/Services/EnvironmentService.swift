import Foundation

enum EnvironmentService {
    /// User-writable directory for one-click yt-dlp self-updates (never mutates signed .app bundle!)
    static var userBinDirectory: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        let dir = appSupport.appendingPathComponent("TuneDrop/bin", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// Bundled self-contained Universal2 engines inside TuneDrop.app/Contents/Resources/bin
    static var bundledBinDirectory: URL? {
        Bundle.main.resourceURL?.appendingPathComponent("bin", isDirectory: true)
    }

    private static var searchDirectories: [String] {
        let home = NSHomeDirectory()
        var dirs: [String] = []
        // Priority 1: User-updated engine bin (latest yt-dlp downloaded via Settings)
        dirs.append(userBinDirectory.path)
        // Priority 2: Bundled self-contained Universal2 bin inside .app
        if let bundled = bundledBinDirectory?.path, FileManager.default.fileExists(atPath: bundled) {
            dirs.append(bundled)
        }
        // Priority 3: Standard system & Homebrew paths (dev / fallback)
        let extras = [
            "/opt/homebrew/bin",
            "/usr/local/bin",
            "\(home)/.local/bin",
            "\(home)/.deno/bin",
            "/usr/bin",
            "/bin"
        ]
        for e in extras where !dirs.contains(e) {
            dirs.append(e)
        }
        if let currentPath = ProcessInfo.processInfo.environment["PATH"] {
            for component in currentPath.split(separator: ":").map(String.init) {
                if !component.isEmpty && !dirs.contains(component) {
                    dirs.append(component)
                }
            }
        }
        return dirs
    }

    static func augmentedEnvironment() -> [String: String] {
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = searchDirectories.joined(separator: ":")
        env["LC_ALL"] = "en_US.UTF-8"
        env["LANG"] = "en_US.UTF-8"
        env["PYTHONUNBUFFERED"] = "1"
        return env
    }

    static func locateExecutable(_ name: String) -> String? {
        let fm = FileManager.default
        // Prefer fast pre-extracted PyInstaller onedir yt-dlp (~0.27s vs 17s onefile unpack!)
        if name == "yt-dlp" {
            let userOnedir = userBinDirectory
                .appendingPathComponent("yt-dlp-dir/yt-dlp_macos").path
            if fm.isExecutableFile(atPath: userOnedir) {
                return userOnedir
            }
            let userOnefile = userBinDirectory.appendingPathComponent("yt-dlp").path
            if fm.isExecutableFile(atPath: userOnefile) {
                return userOnefile
            }
            if let bundledDir = bundledBinDirectory {
                let bundledOnedir = bundledDir
                    .appendingPathComponent("yt-dlp-dir/yt-dlp_macos").path
                if fm.isExecutableFile(atPath: bundledOnedir) {
                    return bundledOnedir
                }
            }
        }
        for dir in searchDirectories {
            let candidate = (dir as NSString).appendingPathComponent(name)
            if fm.isExecutableFile(atPath: candidate) {
                return candidate
            }
        }
        return nil
    }

    static func isBundledOrManaged(path: String) -> Bool {
        if path.hasPrefix(userBinDirectory.path) { return true }
        if let bundled = bundledBinDirectory?.path, path.hasPrefix(bundled) { return true }
        return false
    }

    static func inspectEnvironment() async -> EnvironmentInfo {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let ytDlp = inspectTool("yt-dlp", args: ["--version"])
                let ffmpeg = inspectTool("ffmpeg", args: ["-version"])
                let ffprobe = inspectTool("ffprobe", args: ["-version"])
                let deno = inspectTool("deno", args: ["--version"])
                let brew = inspectTool("brew", args: ["--version"])
                continuation.resume(returning: EnvironmentInfo(
                    ytDlp: ytDlp,
                    ffmpeg: ffmpeg,
                    ffprobe: ffprobe,
                    deno: deno,
                    brew: brew
                ))
            }
        }
    }

    static func probeDurationSeconds(filePath: String, ffprobePath: String?) async -> Double? {
        guard let ffprobePath = ffprobePath ?? locateExecutable("ffprobe"),
              FileManager.default.fileExists(atPath: filePath) else {
            return nil
        }
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                let output = runQuickCommand(
                    executable: ffprobePath,
                    arguments: [
                        "-v", "error",
                        "-show_entries", "format=duration",
                        "-of", "default=noprint_wrappers=1:nokey=1",
                        filePath
                    ]
                )
                let duration = output
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                    .components(separatedBy: .newlines)
                    .first
                    .flatMap { Double($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
                continuation.resume(returning: duration)
            }
        }
    }

    static func fileSizeBytes(atPath path: String) -> Int64? {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: path),
              let number = attrs[.size] as? NSNumber else {
            return nil
        }
        return number.int64Value
    }

    /// Standalone one-click online yt-dlp updater — works on ANY buyer's Mac with ZERO Homebrew/Python needed!
    /// Downloads the official Universal2 onedir `yt-dlp_macos.zip` (starts in 0.27s!) into `~/Library/Application Support/TuneDrop/bin/yt-dlp-dir/`.
    static func updateYtDlpStandalone(
        proxyURL: String?,
        onOutput: @escaping (String) -> Void
    ) async -> (Bool, String) {
        let targetDir = userBinDirectory.appendingPathComponent("yt-dlp-dir", isDirectory: true)
        let stagingDir = userBinDirectory.appendingPathComponent("yt-dlp-staging", isDirectory: true)
        let tempZip = userBinDirectory.appendingPathComponent("yt-dlp_macos.zip.tmp")
        let legacyOnefile = userBinDirectory.appendingPathComponent("yt-dlp")
        let downloadURLs = [
            "https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp_macos.zip",
            "https://ghfast.top/https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp_macos.zip"
        ]

        onOutput(L10n.t("正在连接官方发布源获取最新版 yt-dlp（高速通用架构）...\n", "Fetching latest Universal2 yt-dlp engine from official release...\n"))

        for (idx, rawURL) in downloadURLs.enumerated() {
            if idx > 0 {
                onOutput(L10n.t("官方源连接缓慢，正在自动切换高速镜像重试...\n", "Primary source slow, switching to mirror...\n"))
            }
            let ok = await runCurlDownload(
                url: rawURL,
                outputPath: tempZip.path,
                proxyURL: idx == 0 ? proxyURL : nil,
                onOutput: onOutput
            )
            if ok, let size = fileSizeBytes(atPath: tempZip.path), size > 15_000_000 {
                let fm = FileManager.default
                try? fm.removeItem(at: stagingDir)
                try? fm.createDirectory(at: stagingDir, withIntermediateDirectories: true)

                let unzipped = await runUnzip(zipPath: tempZip.path, destDir: stagingDir.path)
                let stagedBin = stagingDir.appendingPathComponent("yt-dlp_macos")
                if unzipped, fm.fileExists(atPath: stagedBin.path) {
                    do {
                        try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: stagedBin.path)
                        try? fm.removeItem(at: targetDir)
                        try fm.moveItem(at: stagingDir, to: targetDir)
                        try? fm.removeItem(at: legacyOnefile)
                        try? fm.removeItem(at: tempZip)
                        let finalBin = targetDir.appendingPathComponent("yt-dlp_macos")
                        let version = runQuickCommand(executable: finalBin.path, arguments: ["--version"])
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                        if !version.isEmpty {
                            onOutput(L10n.t("更新成功！当前核心版本：\(version)\n", "Updated successfully! Engine version: \(version)\n"))
                            return (true, version)
                        }
                    } catch {
                        onOutput(L10n.t("安装失败：\(error.localizedDescription)\n", "Install failed: \(error.localizedDescription)\n"))
                    }
                }
                try? fm.removeItem(at: stagingDir)
            }
            try? FileManager.default.removeItem(at: tempZip)
        }

        onOutput(L10n.t("未能下载最新版 yt-dlp，请检查网络连接或开启系统代理后重试。\n", "Failed to download latest yt-dlp. Please check your network or proxy settings and retry.\n"))
        return (false, L10n.t("更新失败", "Update Failed"))
    }

    private static func runUnzip(zipPath: String, destDir: String) async -> Bool {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
                proc.arguments = ["-qo", zipPath, "-d", destDir]
                proc.standardOutput = Pipe()
                proc.standardError = Pipe()
                do {
                    try proc.run()
                    proc.waitUntilExit()
                    continuation.resume(returning: proc.terminationStatus == 0)
                } catch {
                    continuation.resume(returning: false)
                }
            }
        }
    }

    private static func runCurlDownload(
        url: String,
        outputPath: String,
        proxyURL: String?,
        onOutput: @escaping (String) -> Void
    ) async -> Bool {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/curl")
                var args = ["-fL", "--retry", "2", "--connect-timeout", "18", "-o", outputPath]
                if let proxyURL, !proxyURL.isEmpty {
                    args.append(contentsOf: ["--proxy", proxyURL])
                }
                args.append(url)
                process.arguments = args
                process.standardOutput = Pipe()
                let errPipe = Pipe()
                process.standardError = errPipe

                do {
                    try process.run()
                    process.waitUntilExit()
                    let ok = process.terminationStatus == 0
                    if !ok {
                        let errStr = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
                        if let last = errStr.components(separatedBy: .newlines).last(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) {
                            onOutput("\(last)\n")
                        }
                    }
                    continuation.resume(returning: ok)
                } catch {
                    onOutput(L10n.t("调用下载器失败：\(error.localizedDescription)\n", "Downloader failed: \(error.localizedDescription)\n"))
                    continuation.resume(returning: false)
                }
            }
        }
    }

    private static func inspectTool(_ name: String, args: [String]) -> ToolStatus {
        guard let path = locateExecutable(name) else {
            return ToolStatus(name: name, path: nil, version: nil, bundled: false)
        }
        let raw = runQuickCommand(executable: path, arguments: args)
        let firstLine = raw
            .components(separatedBy: .newlines)
            .first?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return ToolStatus(
            name: name,
            path: path,
            version: cleanVersionLine(firstLine, tool: name),
            bundled: isBundledOrManaged(path: path)
        )
    }

    private static func cleanVersionLine(_ line: String?, tool: String) -> String? {
        guard let line, !line.isEmpty else { return nil }
        if tool == "ffmpeg" || tool == "ffprobe" {
            let parts = line.split(separator: " ")
            if parts.count >= 3, parts[1] == "version" {
                return String(parts[2])
            }
        } else if tool == "deno" || tool == "brew" {
            let parts = line.split(separator: " ")
            if parts.count >= 2 {
                return String(parts[1])
            }
        }
        return line
    }

    private static func runQuickCommand(executable: String, arguments: [String]) -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.environment = augmentedEnvironment()
        let outPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = Pipe()
        do {
            try process.run()
            let data = outPipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return String(data: data, encoding: .utf8) ?? ""
        } catch {
            return ""
        }
    }
}
