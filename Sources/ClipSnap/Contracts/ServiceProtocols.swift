import AppKit
import Combine
import Foundation

// MARK: - Shared Outcome & Error Types

public enum PermissionStatus: Equatable, Sendable {
    case granted
    case denied
    case unknown

    public var label: String {
        switch self {
        case .granted: return "已授权"
        case .denied: return "未授权"
        case .unknown: return "待检测"
        }
    }
}

public enum PasteOutcome: Equatable, Sendable {
    case pasted
    case copiedOnly(reason: String?)
    case failed(String)

    public var toastMessage: String {
        switch self {
        case .pasted:
            return "已粘贴到目标窗口"
        case .copiedOnly(let reason):
            if let reason, !reason.isEmpty {
                return "已复制到剪贴板（\(reason)）"
            }
            return "已复制到剪贴板"
        case .failed(let message):
            return "操作失败：\(message)"
        }
    }
}

public enum CaptureError: LocalizedError, Sendable {
    case permissionDenied
    case noActiveDisplay
    case captureFailed(String)

    public var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "尚未获得「屏幕录制」权限，请在系统设置中开启后重试。"
        case .noActiveDisplay:
            return "未检测到可用显示器。"
        case .captureFailed(let detail):
            return "截图失败：\(detail)"
        }
    }
}

public struct ScreenCaptureSnapshot: @unchecked Sendable {
    public let image: NSImage
    public let screenFrame: CGRect
    public let scaleFactor: CGFloat

    public init(image: NSImage, screenFrame: CGRect, scaleFactor: CGFloat) {
        self.image = image
        self.screenFrame = screenFrame
        self.scaleFactor = scaleFactor
    }
}

public enum HotKeyAction: String, Sendable {
    case toggleHistory
    case startCapture
}

// MARK: - 1. Clipboard History, Storage & Paste Backend Contract

@MainActor
public protocol ClipboardServiceProtocol: AnyObject {
    var itemsPublisher: AnyPublisher<[ClipboardItem], Never> { get }
    var currentItems: [ClipboardItem] { get }
    var isMonitoringPaused: Bool { get set }

    func startMonitoring()
    func stopMonitoring()

    func loadThumbnail(for item: ClipboardItem) -> NSImage?
    func loadFullImage(for item: ClipboardItem) -> NSImage?

    func togglePin(itemID: UUID)
    func delete(itemID: UUID)
    func clearUnpinnedHistory()

    /// Writes item to system pasteboard and optionally simulates Cmd+V back to previous frontmost app.
    func paste(item: ClipboardItem, plainTextOnly: Bool) async -> PasteOutcome

    /// Copies item to system pasteboard without pasting.
    func copyOnly(item: ClipboardItem, plainTextOnly: Bool) -> PasteOutcome

    /// Persists an edited/captured image to disk & history, writes to pasteboard, and optionally auto-pastes.
    func saveEditedImage(
        _ image: NSImage,
        sourceItemID: UUID?,
        autoPaste: Bool
    ) async -> (item: ClipboardItem?, outcome: PasteOutcome)
}

// MARK: - 2. Screen Capture Backend Contract

@MainActor
public protocol CaptureServiceProtocol: AnyObject {
    /// Captures the active screen (where the cursor currently resides) at native Retina resolution.
    func captureActiveScreen() async throws -> ScreenCaptureSnapshot
}

// MARK: - 3. Global HotKey Backend Contract

@MainActor
public protocol HotKeyServiceProtocol: AnyObject {
    func register(
        historyShortcut: HotKeyShortcut,
        captureShortcut: HotKeyShortcut,
        handler: @escaping @MainActor (HotKeyAction) -> Void
    )
    func unregisterAll()
}

// MARK: - 4. High-Resolution Image Rendering & Export Contract

@MainActor
public protocol ImageRenderServiceProtocol: AnyObject {
    /// Composites base image + crop + all vector & CoreImage mosaic annotations at native Retina resolution.
    func renderFinalImage(from document: AnnotationDocument) -> NSImage
    func exportPNGData(from document: AnnotationDocument) -> Data?
    func saveToFile(document: AnnotationDocument, url: URL) throws
}

// MARK: - 5. macOS System Permission Contract

@MainActor
public protocol PermissionServiceProtocol: AnyObject {
    func accessibilityStatus() -> PermissionStatus
    func requestAccessibilityPermission()
    func screenRecordingStatus() -> PermissionStatus
    func requestScreenRecordingPermission()
}

// MARK: - 6. Settings Persistence & Launch-at-Login Contract

@MainActor
public protocol SettingsStoreProtocol: AnyObject {
    var settings: AppSettings { get set }
    var settingsPublisher: AnyPublisher<AppSettings, Never> { get }
    func resetToDefaults()
}
