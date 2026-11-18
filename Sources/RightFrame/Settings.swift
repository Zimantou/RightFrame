import AppKit

enum FrameColorOption: String, CaseIterable {
    case red
    case orange
    case yellow
    case green
    case blue
    case white
    case rainbow

    var title: String {
        switch self {
        case .red: return "红色"
        case .orange: return "橙色"
        case .yellow: return "黄色"
        case .green: return "绿色"
        case .blue: return "蓝色"
        case .white: return "白色"
        case .rainbow: return "流动彩色"
        }
    }

    var isRainbow: Bool { self == .rainbow }

    var color: NSColor {
        switch self {
        case .red: return .systemRed
        case .orange: return .systemOrange
        case .yellow: return .systemYellow
        case .green: return .systemGreen
        case .blue: return .systemBlue
        case .white: return .white
        case .rainbow: return .white
        }
    }
}

enum FrameDuration: Double, CaseIterable {
    case two = 2
    case four = 4
    case eight = 8
    case untilEscape = 0

    var title: String {
        switch self {
        case .untilEscape: return "直到按 Esc"
        default: return "\(Int(rawValue)) 秒"
        }
    }
}

extension Notification.Name {
    static let rightFrameSettingsChanged = Notification.Name("RightFrameSettingsChanged")
}

final class Settings {
    static let shared = Settings()

    private let defaults: UserDefaults

    private enum Key {
        static let color = "frameColor"
        static let lineWidth = "frameLineWidth"
        static let cornerRadius = "frameCornerRadius"
        static let duration = "frameDuration"
        static let dimOutside = "dimOutside"
        static let dismissOnOutsideClick = "dismissOnOutsideClick"
    }

    private init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        Settings.migrateLegacyDefaultsIfNeeded(into: defaults)
    }

    /// One-time migration from the old bundle identifier, which had to be
    /// abandoned because macOS 26 kept placing its menu bar item off screen.
    private static func migrateLegacyDefaultsIfNeeded(into defaults: UserDefaults) {
        guard defaults.string(forKey: Key.color) == nil else { return }
        guard let legacy = UserDefaults(suiteName: "local.rightframe.app") else { return }
        let keys = [
            Key.color, Key.lineWidth, Key.cornerRadius,
            Key.duration, Key.dimOutside, Key.dismissOnOutsideClick
        ]
        for key in keys {
            if let value = legacy.object(forKey: key) {
                defaults.set(value, forKey: key)
            }
        }
    }

    var color: FrameColorOption {
        get { FrameColorOption(rawValue: defaults.string(forKey: Key.color) ?? "") ?? .red }
        set {
            defaults.set(newValue.rawValue, forKey: Key.color)
            notifyChange()
        }
    }

    var lineWidth: CGFloat {
        get {
            let stored = defaults.object(forKey: Key.lineWidth) as? Double ?? 4
            return CGFloat(min(max(stored, 1), 20))
        }
        set {
            defaults.set(Double(newValue), forKey: Key.lineWidth)
            notifyChange()
        }
    }

    var cornerRadius: CGFloat {
        get {
            let stored = defaults.object(forKey: Key.cornerRadius) as? Double ?? 14
            return CGFloat(min(max(stored, 0), 60))
        }
        set {
            defaults.set(Double(newValue), forKey: Key.cornerRadius)
            notifyChange()
        }
    }

    var duration: FrameDuration {
        get { FrameDuration(rawValue: defaults.object(forKey: Key.duration) as? Double ?? 4) ?? .four }
        set {
            defaults.set(newValue.rawValue, forKey: Key.duration)
            notifyChange()
        }
    }

    var dimOutside: Bool {
        get { defaults.bool(forKey: Key.dimOutside) }
        set {
            defaults.set(newValue, forKey: Key.dimOutside)
            notifyChange()
        }
    }

    var dismissOnOutsideClick: Bool {
        get { defaults.object(forKey: Key.dismissOnOutsideClick) as? Bool ?? true }
        set {
            defaults.set(newValue, forKey: Key.dismissOnOutsideClick)
            notifyChange()
        }
    }

    private func notifyChange() {
        NotificationCenter.default.post(name: .rightFrameSettingsChanged, object: self)
    }
}
