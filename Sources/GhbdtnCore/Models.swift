import Foundation

public enum KeyboardLayoutType: String, Codable, Sendable {
    case english
    case russian

    public var toggled: KeyboardLayoutType {
        self == .english ? .russian : .english
    }
}

public enum RussianLayoutVariant: String, Codable, CaseIterable, Sendable {
    case russianWin = "RussianWin"
    case russianApple = "Russian"

    public var displayName: String {
        switch self {
        case .russianWin: return "Русская (ПК / RussianWin)"
        case .russianApple: return "Русская (Apple)"
        }
    }
}

public enum ModifierHotkey: String, Codable, CaseIterable, Sendable {
    case option = "option"
    case shift = "shift"
    case control = "control"
    case command = "command"
    case fn = "fn"

    public var displayName: String {
        switch self {
        case .option: return "⌥ Option"
        case .shift: return "⇧ Shift"
        case .control: return "⌃ Control"
        case .command: return "⌘ Command"
        case .fn: return "🌐 Fn / Globe"
        }
    }
}

public struct HotkeyConfig: Codable, Equatable, Sendable {
    public var modifier: ModifierHotkey
    public var tapCount: Int // 1, 2, or 3
    public var tapWindowMs: Int // e.g., 350 ms
    public var useCombo: Bool
    public var comboKeyCode: UInt16?
    public var comboModifierMask: UInt64

    public init(
        modifier: ModifierHotkey = .option,
        tapCount: Int = 1,
        tapWindowMs: Int = 350,
        useCombo: Bool = false,
        comboKeyCode: UInt16? = nil,
        comboModifierMask: UInt64 = 0
    ) {
        self.modifier = modifier
        self.tapCount = min(max(tapCount, 1), 3)
        self.tapWindowMs = min(max(tapWindowMs, 150), 800)
        self.useCombo = useCombo
        self.comboKeyCode = comboKeyCode
        self.comboModifierMask = comboModifierMask
    }
}

public struct GhbdtnSettings: Codable, Equatable, Sendable {
    public var autoSwitchEnabled: Bool
    public var hotkey: HotkeyConfig
    public var undoWindowSeconds: Double
    public var safeClipboardFallback: Bool
    public var russianVariant: RussianLayoutVariant
    public var excludedBundleIDs: [String]
    public var launchAtLogin: Bool
    public var debugWordLogging: Bool

    public static let defaultExcludedBundleIDs: [String] = [
        "com.apple.Terminal",
        "com.googlecode.iterm2",
        "com.mitchellh.ghostty",
        "com.microsoft.VSCode",
        "com.todesktop.230313mzl4w4u92", // Cursor
        "com.apple.dt.Xcode"
    ]

    public init(
        autoSwitchEnabled: Bool = true,
        hotkey: HotkeyConfig = HotkeyConfig(),
        undoWindowSeconds: Double = 3.0,
        safeClipboardFallback: Bool = false,
        russianVariant: RussianLayoutVariant = .russianWin,
        excludedBundleIDs: [String] = GhbdtnSettings.defaultExcludedBundleIDs,
        launchAtLogin: Bool = false,
        debugWordLogging: Bool = true
    ) {
        self.autoSwitchEnabled = autoSwitchEnabled
        self.hotkey = hotkey
        self.undoWindowSeconds = undoWindowSeconds
        self.safeClipboardFallback = safeClipboardFallback
        self.russianVariant = russianVariant
        self.excludedBundleIDs = excludedBundleIDs
        self.launchAtLogin = launchAtLogin
        self.debugWordLogging = debugWordLogging
    }
}

public struct RulesData: Codable, Equatable, Sendable {
    public var exceptions: [String]
    public var autoLearnedExceptions: [String]
    public var settings: GhbdtnSettings

    public init(
        exceptions: [String] = [],
        autoLearnedExceptions: [String] = [],
        settings: GhbdtnSettings = GhbdtnSettings()
    ) {
        self.exceptions = exceptions
        self.autoLearnedExceptions = autoLearnedExceptions
        self.settings = settings
    }
}

public struct ImportResult: Equatable, Sendable {
    public let importedCount: Int
    public let totalCount: Int
}
