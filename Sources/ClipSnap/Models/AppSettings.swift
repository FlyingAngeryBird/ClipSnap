import Foundation

public struct HotKeyShortcut: Equatable, Hashable, Codable, Sendable {
    /// Carbon virtual key code (e.g. kVK_ANSI_V = 9, kVK_ANSI_A = 0)
    public var keyCode: UInt32
    /// Carbon modifier bitmask (e.g. optionKey = 2048, cmdKey = 256, shiftKey = 512)
    public var modifiers: UInt32
    /// Human-readable glyph sequence displayed in UI (e.g. "⌥V", "⇧⌘V")
    public var displayLabel: String

    public init(keyCode: UInt32, modifiers: UInt32, displayLabel: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.displayLabel = displayLabel
    }

    public static let defaultHistory = HotKeyShortcut(keyCode: 9, modifiers: 2048, displayLabel: "⌥V")
    public static let altHistoryShiftCmdV = HotKeyShortcut(keyCode: 9, modifiers: 768, displayLabel: "⇧⌘V")
    public static let altHistoryCtrlOptV = HotKeyShortcut(keyCode: 9, modifiers: 6144, displayLabel: "⌃⌥V")

    public static let defaultCapture = HotKeyShortcut(keyCode: 0, modifiers: 2048, displayLabel: "⌥A")
    public static let altCaptureShiftCmdX = HotKeyShortcut(keyCode: 7, modifiers: 768, displayLabel: "⇧⌘X")
    public static let altCaptureOptS = HotKeyShortcut(keyCode: 1, modifiers: 2048, displayLabel: "⌥S")

    public static let historyPresets: [HotKeyShortcut] = [
        .defaultHistory, .altHistoryShiftCmdV, .altHistoryCtrlOptV
    ]

    public static let capturePresets: [HotKeyShortcut] = [
        .defaultCapture, .altCaptureShiftCmdX, .altCaptureOptS
    ]
}

public struct AppSettings: Equatable, Codable, Sendable {
    public var launchAtLogin: Bool
    public var autoPasteEnabled: Bool
    public var ignoreConcealedContent: Bool
    public var maxHistoryCount: Int
    public var historyShortcut: HotKeyShortcut
    public var captureShortcut: HotKeyShortcut
    public var defaultMosaicStyle: MosaicStyle

    public init(
        launchAtLogin: Bool = false,
        autoPasteEnabled: Bool = true,
        ignoreConcealedContent: Bool = true,
        maxHistoryCount: Int = 500,
        historyShortcut: HotKeyShortcut = .defaultHistory,
        captureShortcut: HotKeyShortcut = .defaultCapture,
        defaultMosaicStyle: MosaicStyle = .pixelate
    ) {
        self.launchAtLogin = launchAtLogin
        self.autoPasteEnabled = autoPasteEnabled
        self.ignoreConcealedContent = ignoreConcealedContent
        self.maxHistoryCount = maxHistoryCount
        self.historyShortcut = historyShortcut
        self.captureShortcut = captureShortcut
        self.defaultMosaicStyle = defaultMosaicStyle
    }

    public static let historyCountOptions: [Int] = [100, 300, 500, 1000]
}
