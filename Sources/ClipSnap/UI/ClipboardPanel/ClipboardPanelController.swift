import AppKit
import SwiftUI

private final class FloatingClipboardPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

private final class ClipboardHostingView: NSHostingView<ClipboardPanelView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor
public final class ClipboardPanelController: NSObject, NSWindowDelegate {
    private let viewModel: ClipboardPanelViewModel
    private var panel: FloatingClipboardPanel?
    private var localKeyMonitor: Any?
    private var lastShownAt: Date = .distantPast
    private var memoryReleaseWorkItem: DispatchWorkItem?

    private let panelSize = NSSize(width: 404, height: 590)

    public init(viewModel: ClipboardPanelViewModel) {
        self.viewModel = viewModel
        super.init()
        self.viewModel.onRequestClose = { [weak self] in
            self?.hide()
        }
    }

    public var isVisible: Bool {
        panel?.isVisible ?? false
    }

    public func toggle() {
        if isVisible {
            hide()
        } else {
            show()
        }
    }

    public func show() {
        memoryReleaseWorkItem?.cancel()
        memoryReleaseWorkItem = nil

        viewModel.prepareForPresentation()
        let targetPanel = ensurePanel()
        positionOnActiveScreen(targetPanel)

        lastShownAt = Date()
        targetPanel.alphaValue = 1

        NSApp.activate(ignoringOtherApps: true)
        targetPanel.orderFrontRegardless()
        targetPanel.makeKeyAndOrderFront(nil)

        installKeyMonitor()
    }

    public func hide() {
        removeKeyMonitor()
        guard let panel, panel.isVisible else { return }
        panel.orderOut(nil)
        scheduleIdleMemoryRelease()
    }

    private func ensurePanel() -> FloatingClipboardPanel {
        if let existing = panel, existing.contentView != nil {
            return existing
        }

        let created = panel ?? FloatingClipboardPanel(
            contentRect: NSRect(origin: .zero, size: panelSize),
            styleMask: [.borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        created.isOpaque = false
        created.backgroundColor = .clear
        created.hasShadow = true
        created.level = .floating
        created.hidesOnDeactivate = false
        created.isFloatingPanel = true
        created.isMovableByWindowBackground = true
        created.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        created.delegate = self

        let hosting = ClipboardHostingView(rootView: ClipboardPanelView(viewModel: viewModel))
        hosting.frame = NSRect(origin: .zero, size: panelSize)
        hosting.autoresizingMask = [.width, .height]
        created.contentView = hosting
        created.setContentSize(panelSize)

        panel = created
        return created
    }

    /// Reclaims SwiftUI/Metal backing store after panel stays hidden for 20s to keep idle RSS ultra-low.
    private func scheduleIdleMemoryRelease() {
        memoryReleaseWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                guard let self, let panel = self.panel, !panel.isVisible else { return }
                panel.delegate = nil
                panel.contentView = nil
                panel.close()
                self.panel = nil
                self.viewModel.clearPreviewCache()
            }
        }
        memoryReleaseWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 20, execute: work)
    }

    private func positionOnActiveScreen(_ panel: NSPanel) {
        let screen = NSScreen.screenAtMouseLocation() ?? NSScreen.main
        let frame = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        let size = panel.frame.size
        // Position neatly near cursor horizontally (clamped nicely inside screen) or centered if near edges
        let mouse = NSEvent.mouseLocation
        let desiredX = mouse.x - size.width / 2
        let clampedX = max(frame.minX + 20, min(frame.maxX - size.width - 20, desiredX))
        let origin = NSPoint(
            x: clampedX,
            y: frame.midY - size.height / 2 + 16
        )
        panel.setFrameOrigin(origin)
    }

    // MARK: - NSWindowDelegate

    public func windowDidResignKey(_ notification: Notification) {
        guard !viewModel.isPanelPinned else { return }
        guard Date().timeIntervalSince(lastShownAt) > 0.5 else { return }
        hide()
    }

    // MARK: - Keyboard Navigation

    private func installKeyMonitor() {
        removeKeyMonitor()
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.isVisible else { return event }
            return self.handleKeyEvent(event) ? nil : event
        }
    }

    private func removeKeyMonitor() {
        if let monitor = localKeyMonitor {
            NSEvent.removeMonitor(monitor)
            localKeyMonitor = nil
        }
    }

    private func handleKeyEvent(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let keyCode = event.keyCode

        // Esc: close QuickLook -> clear search -> close panel
        if keyCode == 53 {
            if viewModel.quickLookItemID != nil {
                viewModel.closeQuickLook()
            } else if !viewModel.searchQuery.isEmpty {
                viewModel.searchQuery = ""
            } else {
                hide()
            }
            return true
        }

        // Spacebar (when search box is empty): toggle QuickLook preview
        if keyCode == 49 && flags.isEmpty && viewModel.searchQuery.isEmpty {
            viewModel.toggleQuickLookForSelected()
            return true
        }

        // Up / Down navigation
        if keyCode == 126 {
            viewModel.moveSelection(delta: -1)
            return true
        }
        if keyCode == 125 {
            viewModel.moveSelection(delta: 1)
            return true
        }

        // Tab: cycle filter tabs
        if keyCode == 48 && flags.isEmpty {
            viewModel.cycleFilter()
            return true
        }

        // Enter / Shift+Enter
        if keyCode == 36 || keyCode == 76 {
            let plainOnly = flags.contains(.shift)
            viewModel.pasteSelected(plainTextOnly: plainOnly)
            return true
        }

        // Cmd + 1..9 quick paste
        if flags == .command, let chars = event.charactersIgnoringModifiers, let digit = Int(chars), (1...9).contains(digit) {
            viewModel.pasteItem(atIndex: digit - 1)
            return true
        }

        // Cmd + P: pin toggle
        if flags == .command && event.charactersIgnoringModifiers?.lowercased() == "p" {
            viewModel.togglePinSelected()
            return true
        }

        // Cmd + Backspace: delete item
        if flags == .command && keyCode == 51 {
            viewModel.deleteSelected()
            return true
        }

        // Cmd + , : settings
        if flags == .command && event.charactersIgnoringModifiers == "," {
            viewModel.openSettings()
            return true
        }

        // Cmd + E (always) or bare E (when search empty & image selected)
        let isEKey = event.charactersIgnoringModifiers?.lowercased() == "e"
        if isEKey && viewModel.selectedItem?.kind == .image {
            if flags == .command || (flags.isEmpty && viewModel.searchQuery.isEmpty) {
                viewModel.editSelectedImage()
                return true
            }
        }

        return false
    }
}
