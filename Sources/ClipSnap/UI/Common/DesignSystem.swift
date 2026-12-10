import AppKit
import SwiftUI

// MARK: - Native macOS Vibrancy Background

public struct VisualEffectBackground: NSViewRepresentable {
    public let material: NSVisualEffectView.Material
    public let blendingMode: NSVisualEffectView.BlendingMode
    public let state: NSVisualEffectView.State

    public init(
        material: NSVisualEffectView.Material = .hudWindow,
        blendingMode: NSVisualEffectView.BlendingMode = .behindWindow,
        state: NSVisualEffectView.State = .active
    ) {
        self.material = material
        self.blendingMode = blendingMode
        self.state = state
    }

    public func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = state
        return view
    }

    public func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = state
    }
}

// MARK: - Keycap Shortcut Badge

public struct KeycapBadge: View {
    public let text: String
    public var emphasized: Bool = false

    public init(_ text: String, emphasized: Bool = false) {
        self.text = text
        self.emphasized = emphasized
    }

    public var body: some View {
        Text(text)
            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
            .foregroundStyle(emphasized ? Color.accentColor : Color.secondary)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                    .fill(emphasized ? Color.accentColor.opacity(0.14) : Color.primary.opacity(0.07))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                    .strokeBorder(
                        emphasized ? Color.accentColor.opacity(0.35) : Color.primary.opacity(0.12),
                        lineWidth: 0.5
                    )
            )
    }
}

// MARK: - Subtle Image Transparency Checkerboard

public struct CheckerboardBackdrop: View {
    public let squareSize: CGFloat

    public init(squareSize: CGFloat = 10) {
        self.squareSize = squareSize
    }

    public var body: some View {
        Canvas { context, size in
            let cols = Int(ceil(size.width / squareSize))
            let rows = Int(ceil(size.height / squareSize))
            let light = Color.primary.opacity(0.035)
            let dark = Color.primary.opacity(0.075)
            for row in 0..<rows {
                for col in 0..<cols {
                    let rect = CGRect(
                        x: CGFloat(col) * squareSize,
                        y: CGFloat(row) * squareSize,
                        width: squareSize,
                        height: squareSize
                    )
                    context.fill(Path(rect), with: .color((row + col).isMultiple(of: 2) ? light : dark))
                }
            }
        }
    }
}

// MARK: - Lightweight Floating HUD Toast

@MainActor
public final class HUDToastPresenter {
    public static let shared = HUDToastPresenter()

    private var window: NSPanel?
    private var dismissWorkItem: DispatchWorkItem?

    private init() {}

    public func show(_ message: String, symbolName: String = "checkmark.circle.fill", duration: TimeInterval = 1.5) {
        dismissWorkItem?.cancel()

        let hosting = NSHostingView(rootView: HUDToastView(message: message, symbolName: symbolName))
        let fittingSize = hosting.fittingSize
        let width = max(170, min(420, fittingSize.width + 8))
        let height = max(38, fittingSize.height)

        let screen = NSScreen.screenAtMouseLocation() ?? NSScreen.main
        let visibleFrame = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        let origin = NSPoint(
            x: visibleFrame.midX - width / 2,
            y: visibleFrame.minY + 76
        )

        let panel: NSPanel
        if let existing = window {
            panel = existing
            panel.contentView = hosting
            panel.setFrame(NSRect(origin: origin, size: NSSize(width: width, height: height)), display: true)
        } else {
            panel = NSPanel(
                contentRect: NSRect(origin: origin, size: NSSize(width: width, height: height)),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = true
            panel.level = .statusBar
            panel.ignoresMouseEvents = true
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
            panel.contentView = hosting
            window = panel
        }

        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.14
            panel.animator().alphaValue = 1
        }

        let work = DispatchWorkItem { [weak self] in
            guard let self, let panel = self.window else { return }
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.22
                panel.animator().alphaValue = 0
            }, completionHandler: {
                Task { @MainActor in
                    panel.orderOut(nil)
                    panel.contentView = nil
                    if self.window === panel {
                        self.window = nil
                    }
                }
            })
        }
        dismissWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: work)
    }
}

private struct HUDToastView: View {
    let message: String
    let symbolName: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbolName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.accentColor)
            Text(message)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(
            VisualEffectBackground(material: .hudWindow, blendingMode: .behindWindow)
                .clipShape(Capsule())
        )
        .overlay(
            Capsule()
                .strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.5)
        )
    }
}

// MARK: - NSScreen Helper

public extension NSScreen {
    static func screenAtMouseLocation() -> NSScreen? {
        let mouse = NSEvent.mouseLocation
        return screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? main
    }
}

// MARK: - Native Apple Menu Bar Icon

public enum MenuBarIconFactory {
    /// Clean Apple native Retina SF Symbol (`bird.fill`) for the macOS menu bar.
    public static func makeTemplateIcon() -> NSImage {
        let config = NSImage.SymbolConfiguration(pointSize: 14.5, weight: .medium)
        if let bird = NSImage(systemSymbolName: "bird.fill", accessibilityDescription: "ClipSnap")?
            .withSymbolConfiguration(config) {
            bird.isTemplate = true
            return bird
        }
        let fallback = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: "ClipSnap") ?? NSImage()
        fallback.isTemplate = true
        return fallback
    }
}
