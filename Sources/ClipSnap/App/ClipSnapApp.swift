import AppKit
import Foundation

@MainActor
public final class ClipSnapAppDelegate: NSObject, NSApplicationDelegate {
    private let container: AppContainer
    private var statusItem: NSStatusItem?

    private lazy var panelViewModel: ClipboardPanelViewModel = {
        let vm = ClipboardPanelViewModel(
            clipboardService: container.clipboardService,
            settingsStore: container.settingsStore
        )
        vm.onWillPaste = { [weak self] in self?.rememberPasteTarget() }
        vm.onRequestEditImage = { [weak self] item, image in
            self?.openAnnotationEditor(image: image, sourceItemID: item.id)
        }
        vm.onRequestCapture = { [weak self] in
            self?.startAreaCapture()
        }
        vm.onRequestSettings = { [weak self] in
            self?.openSettings()
        }
        return vm
    }()

    private lazy var panelController: ClipboardPanelController = {
        ClipboardPanelController(viewModel: panelViewModel)
    }()

    private let captureOverlayController = CaptureOverlayWindowController()
    private let editorWindowController = AnnotationEditorWindowController()
    private let settingsWindowController = SettingsWindowController()

    public override init() {
        self.container = CommandLine.arguments.contains("--mock") ? .mock() : .live()
        super.init()
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        // Enforce single instance unless explicitly relaunching (--relaunch)
        if !CommandLine.arguments.contains("--relaunch"),
           let bundleID = Bundle.main.bundleIdentifier {
            let currentPID = ProcessInfo.processInfo.processIdentifier
            let existing = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
                .filter { $0.processIdentifier != currentPID && !$0.isTerminated }
            if let primary = existing.first {
                primary.activate()
                NSApp.terminate(nil)
                return
            }
        }

        NSApp.setActivationPolicy(.accessory)

        setupMenuBar()
        bindHotKeys(using: container.settingsStore.settings)
        container.clipboardService.startMonitoring()

        // Present the floating clipboard panel on launch so user can interact immediately
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            self?.showHistory()
        }
    }

    public func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showHistory()
        return true
    }

    public func applicationWillTerminate(_ notification: Notification) {
        container.hotKeyService.unregisterAll()
        container.clipboardService.stopMonitoring()
    }

    // MARK: - Menu Bar (Left-Click = Instant Panel Toggle, Right-Click = Context Menu)

    private func setupMenuBar() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            let image = MenuBarIconFactory.makeTemplateIcon()
            button.image = image
            button.toolTip = "ClipSnap（左键呼出剪贴板 · 右键打开菜单）"
            button.target = self
            button.action = #selector(handleStatusBarClick(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        self.statusItem = item
    }

    @objc private func handleStatusBarClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            toggleHistory()
            return
        }
        let isRightClick = (event.type == .rightMouseUp) || event.modifierFlags.contains(.control)
        if isRightClick {
            presentContextMenu()
        } else {
            toggleHistory()
        }
    }

    private func presentContextMenu() {
        guard let statusItem else { return }
        let menu = buildStatusMenu()
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    private func buildStatusMenu() -> NSMenu {
        let menu = NSMenu()
        let settings = container.settingsStore.settings
        let clipboard = container.clipboardService

        @discardableResult
        func add(_ title: String, action: Selector, key: String = "", icon: String? = nil) -> NSMenuItem {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
            item.target = self
            if let icon { item.image = NSImage(systemSymbolName: icon, accessibilityDescription: nil) }
            return item
        }

        add(
            "打开剪贴板浮窗  (\(settings.historyShortcut.displayLabel))",
            action: #selector(menuToggleHistory), icon: "rectangle.stack"
        )
        add(
            "区域截图与原地标注  (\(settings.captureShortcut.displayLabel))",
            action: #selector(menuStartCapture), icon: "scissors"
        )
        menu.addItem(.separator())

        let recents = clipboard.currentItems.prefix(3)
        if !recents.isEmpty {
            menu.addItem(withTitle: "最近记录（点击直接复制）", action: nil, keyEquivalent: "").isEnabled = false
            for entry in recents {
                let title = String(entry.previewTitle.prefix(30))
                add(entry.isPinned ? "📌 \(title)" : title, action: #selector(menuCopyRecentItem(_:)))
                    .representedObject = entry.id
            }
            menu.addItem(.separator())
        }

        let paused = clipboard.isMonitoringPaused
        add(paused ? "恢复监听剪贴板" : "暂停监听剪贴板", action: #selector(menuTogglePause))
            .state = paused ? .on : .off
        add("偏好设置…", action: #selector(menuOpenSettings), key: ",")
        menu.addItem(.separator())
        add("退出 ClipSnap", action: #selector(menuQuit), key: "q")
        return menu
    }

    // MARK: - Actions & Flow Coordination

    private func bindHotKeys(using settings: AppSettings) {
        container.hotKeyService.register(
            historyShortcut: settings.historyShortcut,
            captureShortcut: settings.captureShortcut
        ) { [weak self] action in
            switch action {
            case .toggleHistory:
                self?.toggleHistory()
            case .startCapture:
                self?.startAreaCapture()
            }
        }
    }

    @objc private func menuToggleHistory() {
        toggleHistory()
    }

    @objc private func menuStartCapture() {
        startAreaCapture()
    }

    @objc private func menuCopyRecentItem(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID,
              let item = container.clipboardService.currentItems.first(where: { $0.id == id }) else { return }
        let outcome = container.clipboardService.copyOnly(item: item, plainTextOnly: false)
        HUDToastPresenter.shared.show(outcome.toastMessage, symbolName: "doc.on.clipboard.fill")
    }

    @objc private func menuTogglePause() {
        container.clipboardService.isMonitoringPaused.toggle()
        let msg = container.clipboardService.isMonitoringPaused ? "已暂停监听剪贴板" : "已恢复监听剪贴板"
        HUDToastPresenter.shared.show(msg, symbolName: "pause.circle.fill")
    }

    @objc private func menuOpenSettings() {
        openSettings()
    }

    @objc private func menuQuit() {
        NSApp.terminate(nil)
    }

    private func showHistory() {
        rememberPasteTarget()
        panelController.show()
    }

    private func toggleHistory() {
        if !panelController.isVisible { rememberPasteTarget() }
        panelController.toggle()
    }

    private func rememberPasteTarget() {
        (container.clipboardService as? ClipboardService)?.rememberPasteTarget()
    }

    private func startAreaCapture() {
        rememberPasteTarget()
        let wasPanelVisible = panelController.isVisible
        panelController.hide()
        Task { @MainActor in
            if wasPanelVisible {
                // Allow WindowServer to finish compositing out our floating panel before ScreenCaptureKit snaps
                try? await Task.sleep(for: .milliseconds(90))
            }
            do {
                let snapshot = try await container.captureService.captureActiveScreen()
                captureOverlayController.present(
                    snapshot: snapshot,
                    defaultMosaicStyle: container.settingsStore.settings.defaultMosaicStyle
                ) { [weak self] action in
                    guard let self else { return }
                    switch action {
                    case .finished(let finalImage, let autoPaste):
                        Task { @MainActor in
                            let result = await self.container.clipboardService.saveEditedImage(
                                finalImage,
                                sourceItemID: nil,
                                autoPaste: autoPaste
                            )
                            HUDToastPresenter.shared.show(result.outcome.toastMessage, symbolName: "checkmark.circle.fill")
                        }

                    case .savePNG(let finalImage):
                        self.saveImageWithPanel(finalImage)

                    case .openStudio(let baseImage, let existingElements):
                        self.openAnnotationEditor(
                            image: baseImage,
                            sourceItemID: nil,
                            initialElements: existingElements
                        )

                    case .cancel:
                        break
                    }
                }
            } catch CaptureError.permissionDenied {
                container.permissionService.requestScreenRecordingPermission()
                HUDToastPresenter.shared.show("请先在系统设置中开启「屏幕录制」权限，开启后重试", symbolName: "lock.shield.fill", duration: 2.6)
            } catch {
                HUDToastPresenter.shared.show(error.localizedDescription, symbolName: "exclamationmark.triangle.fill", duration: 2.2)
            }
        }
    }

    private func saveImageWithPanel(_ image: NSImage) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        panel.nameFieldStringValue = "ClipSnap-\(formatter.string(from: Date())).png"
        panel.canCreateDirectories = true

        guard panel.runModal() == .OK, let url = panel.url else { return }
        let doc = AnnotationDocument(baseImage: image)
        do {
            try container.renderService.saveToFile(document: doc, url: url)
            HUDToastPresenter.shared.show("已保存至 \(url.lastPathComponent)", symbolName: "square.and.arrow.down.fill")
        } catch {
            HUDToastPresenter.shared.show("保存失败：\(error.localizedDescription)", symbolName: "exclamationmark.triangle.fill")
        }
    }

    private func openAnnotationEditor(
        image: NSImage,
        sourceItemID: UUID?,
        initialElements: [AnnotationElement] = []
    ) {
        editorWindowController.open(
            image: image,
            sourceItemID: sourceItemID,
            initialElements: initialElements,
            clipboardService: container.clipboardService,
            renderService: container.renderService,
            defaultMosaicStyle: container.settingsStore.settings.defaultMosaicStyle
        )
    }

    private func openSettings() {
        let vm = SettingsViewModel(
            settingsStore: container.settingsStore,
            permissionService: container.permissionService,
            clipboardService: container.clipboardService,
            isMockBackend: container.isMockMode
        ) { [weak self] updated in
            self?.bindHotKeys(using: updated)
        }
        settingsWindowController.show(viewModel: vm)
    }
}
