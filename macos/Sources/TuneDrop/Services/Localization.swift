import Foundation

enum AppLanguage: String, CaseIterable, Identifiable, Codable {
    case system
    case zh
    case en

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: return L10n.t("跟随系统", "System")
        case .zh: return "简体中文"
        case .en: return "English"
        }
    }

    var isEnglish: Bool {
        switch self {
        case .zh: return false
        case .en: return true
        case .system: return L10n.systemIsEnglish
        }
    }
}

enum L10n {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var _preference: AppLanguage = .system

    static var systemIsEnglish: Bool {
        guard let first = Locale.preferredLanguages.first?.lowercased() else { return false }
        return !first.hasPrefix("zh")
    }

    static func setPreference(_ pref: AppLanguage) {
        lock.lock()
        _preference = pref
        lock.unlock()
    }

    static var isEnglish: Bool {
        lock.lock()
        let p = _preference
        lock.unlock()
        return p.isEnglish
    }

    @inline(__always)
    static func t(_ zh: String, _ en: String) -> String {
        isEnglish ? en : zh
    }
}
