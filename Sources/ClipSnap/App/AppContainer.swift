import Foundation

/// Single dependency injection wiring point between Frontend UI and Backend Core.
@MainActor
public final class AppContainer {
    public let clipboardService: ClipboardServiceProtocol
    public let captureService: CaptureServiceProtocol
    public let hotKeyService: HotKeyServiceProtocol
    public let renderService: ImageRenderServiceProtocol
    public let permissionService: PermissionServiceProtocol
    public let settingsStore: SettingsStoreProtocol
    public let isMockMode: Bool

    public init(
        clipboardService: ClipboardServiceProtocol,
        captureService: CaptureServiceProtocol,
        hotKeyService: HotKeyServiceProtocol,
        renderService: ImageRenderServiceProtocol,
        permissionService: PermissionServiceProtocol,
        settingsStore: SettingsStoreProtocol,
        isMockMode: Bool
    ) {
        self.clipboardService = clipboardService
        self.captureService = captureService
        self.hotKeyService = hotKeyService
        self.renderService = renderService
        self.permissionService = permissionService
        self.settingsStore = settingsStore
        self.isMockMode = isMockMode
    }

    /// Frontend interactive preview container using in-memory mocks and procedural sample screenshots.
    public static func mock() -> AppContainer {
        AppContainer(
            clipboardService: MockClipboardService(),
            captureService: MockCaptureService(),
            hotKeyService: MockHotKeyService(),
            renderService: DefaultImageRenderService(),
            permissionService: MockPermissionService(),
            settingsStore: MockSettingsStore(),
            isMockMode: true
        )
    }

    public static func live() -> AppContainer {
        let settings = SettingsStore()
        let permissions = PermissionService()
        return AppContainer(
            clipboardService: ClipboardService(settingsStore: settings, permissionService: permissions),
            captureService: CaptureService(permissions: permissions),
            hotKeyService: HotKeyService(),
            renderService: DefaultImageRenderService(),
            permissionService: permissions,
            settingsStore: settings,
            isMockMode: false
        )
    }
}
