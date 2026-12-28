import Foundation
import CFNetwork

struct SystemProxySnapshot: Equatable {
    let httpProxy: String?
    let httpsProxy: String?
    let socksProxy: String?

    var preferredURL: String? {
        httpsProxy ?? httpProxy ?? socksProxy
    }

    var summary: String {
        if let preferred = preferredURL {
            return preferred
        }
        return L10n.t("未开启系统代理", "Direct (No System Proxy)")
    }
}

enum ProxyService {
    static func detectSystemProxy() -> SystemProxySnapshot {
        guard let unmanaged = CFNetworkCopySystemProxySettings(),
              let dict = unmanaged.takeRetainedValue() as? [String: Any] else {
            return SystemProxySnapshot(httpProxy: nil, httpsProxy: nil, socksProxy: nil)
        }

        let httpEnabled = (dict[kCFNetworkProxiesHTTPEnable as String] as? NSNumber)?.boolValue ?? false
        let httpHost = dict[kCFNetworkProxiesHTTPProxy as String] as? String
        let httpPort = (dict[kCFNetworkProxiesHTTPPort as String] as? NSNumber)?.intValue
        let httpURL: String? = (httpEnabled && httpHost != nil && !(httpHost ?? "").isEmpty && (httpPort ?? 0) > 0)
            ? "http://\(httpHost!):\(httpPort!)"
            : nil

        let httpsEnabled = (dict[kCFNetworkProxiesHTTPSEnable as String] as? NSNumber)?.boolValue ?? false
        let httpsHost = dict[kCFNetworkProxiesHTTPSProxy as String] as? String
        let httpsPort = (dict[kCFNetworkProxiesHTTPSPort as String] as? NSNumber)?.intValue
        let httpsURL: String? = (httpsEnabled && httpsHost != nil && !(httpsHost ?? "").isEmpty && (httpsPort ?? 0) > 0)
            ? "http://\(httpsHost!):\(httpsPort!)"
            : nil

        let socksEnabled = (dict[kCFNetworkProxiesSOCKSEnable as String] as? NSNumber)?.boolValue ?? false
        let socksHost = dict[kCFNetworkProxiesSOCKSProxy as String] as? String
        let socksPort = (dict[kCFNetworkProxiesSOCKSPort as String] as? NSNumber)?.intValue
        let socksURL: String? = (socksEnabled && socksHost != nil && !(socksHost ?? "").isEmpty && (socksPort ?? 0) > 0)
            ? "socks5://\(socksHost!):\(socksPort!)"
            : nil

        return SystemProxySnapshot(
            httpProxy: httpURL,
            httpsProxy: httpsURL,
            socksProxy: socksURL
        )
    }

    /// Resolves the primary proxy argument to pass to yt-dlp for a given mode.
    /// Returns:
    /// - `.some(url)` -> pass `--proxy url`
    /// - `.some("")` -> pass `--proxy ""` (force direct)
    /// - `.none` -> do not pass `--proxy`
    static func resolvePrimaryProxy(mode: ProxyMode, manualURL: String) -> String? {
        switch mode {
        case .autoSystem:
            return detectSystemProxy().preferredURL
        case .directWithFallback:
            return "" // First attempt forces direct
        case .manual:
            let trimmed = manualURL.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        case .disabled:
            return ""
        }
    }
}
