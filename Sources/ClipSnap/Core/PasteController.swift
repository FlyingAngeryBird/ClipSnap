import AppKit
import Carbon.HIToolbox
import Foundation

@MainActor
final class PasteController {
    private let pasteboard: NSPasteboard
    private let monitor: ClipboardMonitor
    private let permissionService: PermissionServiceProtocol
    private var lastExternalApp: NSRunningApplication?
    private(set) var previousApp: NSRunningApplication?
    private var activationObserver: Any?

    init(pasteboard: NSPasteboard, monitor: ClipboardMonitor, permissionService: PermissionServiceProtocol) {
        self.pasteboard = pasteboard
        self.monitor = monitor
        self.permissionService = permissionService
    }

    func startTrackingFrontmostApp() {
        guard activationObserver == nil else { return }
        let workspace = NSWorkspace.shared
        rememberExternalApp(workspace.frontmostApplication)
        activationObserver = workspace.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] notification in
            MainActor.assumeIsolated {
                let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                self?.rememberExternalApp(app)
            }
        }
    }

    func stopTrackingFrontmostApp() {
        if let activationObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(activationObserver)
            self.activationObserver = nil
        }
    }

    func rememberPasteTarget() {
        let frontmost = NSWorkspace.shared.frontmostApplication
        if let frontmost, frontmost.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            rememberExternalApp(frontmost)
        }
        previousApp = lastExternalApp
    }

    private func rememberExternalApp(_ application: NSRunningApplication?) {
        guard let application, application.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
        lastExternalApp = application
    }

    func write(_ objects: [any NSPasteboardWriting]) -> Int? {
        pasteboard.clearContents()
        let written = pasteboard.writeObjects(objects)
        let changeCount = pasteboard.changeCount
        monitor.acknowledgeWrite(changeCount: changeCount)
        return written ? changeCount : nil
    }

    func returnToTarget(_ target: NSRunningApplication?, autoPaste: Bool, changeCount: Int) async -> PasteOutcome {
        if let target, !target.isTerminated, !target.isActive {
            if NSRunningApplication.current.isActive {
                NSApp.yieldActivation(to: target)
                if !target.activate(from: .current, options: []) {
                    target.activate()
                }
            } else {
                target.activate()
            }
        }

        guard autoPaste else { return .copiedOnly(reason: nil) }
        guard permissionService.accessibilityStatus() == .granted else {
            return .copiedOnly(reason: "未开启辅助功能")
        }
        guard let target, !target.isTerminated else {
            return .copiedOnly(reason: "原窗口不可用")
        }
        let deadline = ContinuousClock.now + .milliseconds(500)
        do {
            try await Task.sleep(for: .milliseconds(70))
            while NSWorkspace.shared.frontmostApplication?.processIdentifier != target.processIdentifier {
                guard !target.isTerminated, ContinuousClock.now < deadline else {
                    return .copiedOnly(reason: "无法切回原窗口")
                }
                try await Task.sleep(for: .milliseconds(25))
            }
        } catch {
            return .copiedOnly(reason: nil)
        }

        guard pasteboard.changeCount == changeCount else {
            return .copiedOnly(reason: "剪贴板已变化")
        }
        guard permissionService.accessibilityStatus() == .granted,
              let source = CGEventSource(stateID: .privateState),
              let keyDown = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false)
        else { return .copiedOnly(reason: "无法发送粘贴快捷键") }
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == target.processIdentifier else {
            return .copiedOnly(reason: "无法切回原窗口")
        }

        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        keyDown.postToPid(target.processIdentifier)
        keyUp.postToPid(target.processIdentifier)
        return .pasted
    }
}
