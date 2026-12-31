import AppKit
import SwiftUI

@MainActor
public final class AnnotationEditorWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private var viewModel: AnnotationEditorViewModel?
    private var localKeyMonitor: Any?

    public func open(
        image: NSImage,
        sourceItemID: UUID?,
        initialElements: [AnnotationElement] = [],
        clipboardService: ClipboardServiceProtocol,
        renderService: ImageRenderServiceProtocol,
        defaultMosaicStyle: MosaicStyle
    ) {
        close()

        let document = AnnotationDocument(baseImage: image, sourceItemID: sourceItemID)
        for element in initialElements {
            document.addElement(element)
        }
        document.selectedElementID = nil
        let vm = AnnotationEditorViewModel(
            document: document,
            clipboardService: clipboardService,
            renderService: renderService,
            defaultMosaicStyle: defaultMosaicStyle
        )
        vm.onRequestClose = { [weak self] in
            self?.close()
        }
        self.viewModel = vm

        let screenFrame = (NSScreen.screenAtMouseLocation() ?? NSScreen.main)?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let chromeHeight: CGFloat = 160
        let chromeWidth: CGFloat = 72
        let maxW = screenFrame.width * 0.85
        let maxH = screenFrame.height * 0.85

        let fitScaleW = (maxW - chromeWidth) / max(1, image.size.width)
        let fitScaleH = (maxH - chromeHeight) / max(1, image.size.height)
        let autoZoom = min(1.0, min(fitScaleW, fitScaleH))
        vm.zoomScale = max(0.35, (autoZoom * 100).rounded() / 100)

        let winW = max(860, min(maxW, image.size.width * vm.zoomScale + chromeWidth))
        let winH = max(590, min(maxH, image.size.height * vm.zoomScale + chromeHeight))
        let origin = NSPoint(x: screenFrame.midX - winW / 2, y: screenFrame.midY - winH / 2)

        let win = NSWindow(
            contentRect: NSRect(origin: origin, size: NSSize(width: winW, height: winH)),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        win.title = "ClipSnap 矢量标注画板"
        win.titlebarAppearsTransparent = true
        win.isReleasedWhenClosed = false
        win.minSize = NSSize(width: 840, height: 580)
        win.delegate = self

        let hosting = NSHostingView(rootView: AnnotationEditorView(viewModel: vm))
        hosting.frame = NSRect(origin: .zero, size: NSSize(width: winW, height: winH))
        hosting.autoresizingMask = [.width, .height]
        win.contentView = hosting
        win.setContentSize(NSSize(width: winW, height: winH))
        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        self.window = win
        installKeyMonitor()
    }

    public func close() {
        removeKeyMonitor()
        window?.orderOut(nil)
        window?.contentView = nil
        window = nil
        viewModel = nil
    }

    public func windowWillClose(_ notification: Notification) {
        removeKeyMonitor()
        window?.contentView = nil
        window = nil
        viewModel = nil
    }

    private func installKeyMonitor() {
        removeKeyMonitor()
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let win = self.window, win.isKeyWindow else { return event }
            return self.handleKey(event) ? nil : event
        }
    }

    private func removeKeyMonitor() {
        if let monitor = localKeyMonitor {
            NSEvent.removeMonitor(monitor)
            localKeyMonitor = nil
        }
    }

    private func handleKey(_ event: NSEvent) -> Bool {
        guard let vm = viewModel else { return false }
        if vm.isEditingInlineText {
            return false
        }

        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let key = event.charactersIgnoringModifiers?.lowercased() ?? ""

        // Undo / Redo
        if flags == .command && key == "z" {
            vm.document.undo()
            return true
        }
        if flags == [.command, .shift] && key == "z" {
            vm.document.redo()
            return true
        }

        // Copy only (Cmd+C)
        if flags == .command && key == "c" {
            vm.commit(autoPaste: false)
            return true
        }

        // Save PNG (Cmd+S)
        if flags == .command && key == "s" {
            vm.savePNGToDisk()
            return true
        }

        // Enter / Cmd+Enter: Apply pending crop OR Commit & paste
        if event.keyCode == 36 || event.keyCode == 76 {
            if vm.activeTool == .crop && vm.pendingCropRect != nil {
                vm.applyPendingCrop()
            } else {
                vm.commit(autoPaste: true)
            }
            return true
        }

        // Esc: cancel crop or close editor
        if event.keyCode == 53 {
            if vm.activeTool == .crop && vm.pendingCropRect != nil {
                vm.cancelPendingCrop()
            } else {
                close()
            }
            return true
        }

        // Delete / Backspace selected annotation
        if (event.keyCode == 51 || event.keyCode == 117) && vm.document.selectedElementID != nil {
            vm.document.deleteSelected()
            return true
        }

        // Single-key tool switching (no modifiers)
        if flags.isEmpty {
            if let matchedTool = AnnotationTool.allCases.first(where: { $0.shortcutKey.lowercased() == key }) {
                vm.selectTool(matchedTool)
                return true
            }
        }

        return false
    }
}
