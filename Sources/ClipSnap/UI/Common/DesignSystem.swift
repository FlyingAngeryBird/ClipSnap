import AppKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Luminous Atelier Design Tokens (Zero-Overhead Native Glass System)

public enum ClipSnapTheme {
    /// Signature Indigo-Cobalt accent — calmer and more jewel-like than raw system blue.
    public static func accent(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(.sRGB, red: 0.39, green: 0.54, blue: 1.0, opacity: 1.0)
            : Color(.sRGB, red: 0.23, green: 0.42, blue: 0.95, opacity: 1.0)
    }

    public static let accentPrimary = Color(.sRGB, red: 0.27, green: 0.46, blue: 0.97, opacity: 1.0)
    public static let accentSecondary = Color(.sRGB, red: 0.42, green: 0.38, blue: 0.95, opacity: 1.0)
    public static let pinAmber = Color(.sRGB, red: 0.93, green: 0.60, blue: 0.12, opacity: 1.0)
    public static let emerald = Color(.sRGB, red: 0.15, green: 0.74, blue: 0.45, opacity: 1.0)
    public static let dangerRose = Color(.sRGB, red: 0.92, green: 0.28, blue: 0.32, opacity: 1.0)

    /// Jewel gradient for primary CTA pills (Screenshot / Finish & Paste).
    public static let primaryPillGradient = LinearGradient(
        colors: [
            Color(.sRGB, red: 0.29, green: 0.49, blue: 0.98, opacity: 1.0),
            Color(.sRGB, red: 0.39, green: 0.38, blue: 0.94, opacity: 1.0)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// Adaptive background tint veil layered above NSVisualEffectView so both bright and dark desktop wallpapers stay crisp and creamy.
    public static func windowVeil(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(.sRGB, red: 0.08, green: 0.09, blue: 0.12, opacity: 0.46)
            : Color(.sRGB, red: 0.98, green: 0.985, blue: 1.0, opacity: 0.56)
    }

    /// Top-lit specular outer rim border for floating windows and toolbars.
    public static func panelRimGradient(for scheme: ColorScheme) -> LinearGradient {
        if scheme == .dark {
            return LinearGradient(
                colors: [
                    Color.white.opacity(0.26),
                    Color.white.opacity(0.10),
                    Color.white.opacity(0.06)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        } else {
            return LinearGradient(
                colors: [
                    Color.white.opacity(0.85),
                    Color.black.opacity(0.10),
                    Color.black.opacity(0.16)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    /// Recessed track fill used by segmented filter rails and search capsules.
    public static func recessedTrackFill(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.055)
            : Color.black.opacity(0.048)
    }

    /// Zero-shadow single-pass card surface fill for locked 120Hz scrolling.
    public static func cardFill(isSelected: Bool, isHovered: Bool, scheme: ColorScheme) -> Color {
        if isSelected {
            return scheme == .dark
                ? Color(.sRGB, red: 0.33, green: 0.48, blue: 0.98, opacity: 0.18)
                : Color(.sRGB, red: 0.24, green: 0.44, blue: 0.96, opacity: 0.10)
        }
        if isHovered {
            return scheme == .dark
                ? Color.white.opacity(0.095)
                : Color.white.opacity(0.86)
        }
        return scheme == .dark
            ? Color.white.opacity(0.052)
            : Color.white.opacity(0.64)
    }

    /// Top-lit specular hairline border for feed cards (replaces expensive per-card drop shadows).
    public static func cardBorderGradient(isSelected: Bool, isHovered: Bool, scheme: ColorScheme) -> LinearGradient {
        if isSelected {
            let accentCol = accent(for: scheme)
            return LinearGradient(
                colors: [accentCol.opacity(0.72), accentCol.opacity(0.36)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        if scheme == .dark {
            let top = isHovered ? 0.22 : 0.12
            let bottom = isHovered ? 0.10 : 0.05
            return LinearGradient(
                colors: [Color.white.opacity(top), Color.white.opacity(bottom)],
                startPoint: .top,
                endPoint: .bottom
            )
        } else {
            let top = isHovered ? 0.95 : 0.80
            let bottom = isHovered ? 0.13 : 0.075
            return LinearGradient(
                colors: [Color.white.opacity(top), Color.black.opacity(bottom)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }
}

// MARK: - Ultra-Light Memory-Bounded App & File Icon Cache

@MainActor
public final class AppIconCache {
    public static let shared = AppIconCache()

    private let appIcons: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 48
        return cache
    }()

    private let fileIcons: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 32
        return cache
    }()

    private var missingBundleIDs = Set<String>()

    private init() {}

    public func icon(forBundleID bundleID: String?) -> NSImage? {
        guard let bundleID, !bundleID.isEmpty else { return nil }
        if bundleID == "com.clipsnap.app" {
            return nil
        }
        let key = bundleID as NSString
        if let cached = appIcons.object(forKey: key) {
            return cached
        }
        if missingBundleIDs.contains(bundleID) {
            return nil
        }
        guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            missingBundleIDs.insert(bundleID)
            return nil
        }
        let rawIcon = NSWorkspace.shared.icon(forFile: appURL.path)
        let small = NSImage(size: NSSize(width: 16, height: 16))
        small.lockFocus()
        NSGraphicsContext.current?.imageInterpolation = .high
        rawIcon.draw(
            in: NSRect(x: 0, y: 0, width: 16, height: 16),
            from: .zero,
            operation: .sourceOver,
            fraction: 1.0
        )
        small.unlockFocus()
        appIcons.setObject(small, forKey: key)
        return small
    }

    public func fileIcon(forPath path: String) -> NSImage {
        let ext = URL(fileURLWithPath: path).pathExtension.lowercased()
        let cacheKey = (ext.isEmpty ? "__generic_file__" : ext) as NSString
        if let cached = fileIcons.object(forKey: cacheKey) {
            return cached
        }
        let raw: NSImage
        if !ext.isEmpty, let contentType = UTType(filenameExtension: ext) {
            raw = NSWorkspace.shared.icon(for: contentType)
        } else {
            raw = NSWorkspace.shared.icon(forFile: path)
        }
        let sized = NSImage(size: NSSize(width: 28, height: 28))
        sized.lockFocus()
        NSGraphicsContext.current?.imageInterpolation = .high
        raw.draw(
            in: NSRect(x: 0, y: 0, width: 28, height: 28),
            from: .zero,
            operation: .sourceOver,
            fraction: 1.0
        )
        sized.unlockFocus()
        fileIcons.setObject(sized, forKey: cacheKey)
        return sized
    }

    public func clear() {
        appIcons.removeAllObjects()
        fileIcons.removeAllObjects()
        missingBundleIDs.removeAll()
    }
}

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

// MARK: - Machined Tactile Keycap Badge

public struct KeycapBadge: View {
    @Environment(\.colorScheme) private var colorScheme
    public let text: String
    public var emphasized: Bool = false
    public var onAccent: Bool = false

    public init(_ text: String, emphasized: Bool = false, onAccent: Bool = false) {
        self.text = text
        self.emphasized = emphasized
        self.onAccent = onAccent
    }

    public var body: some View {
        let accent = ClipSnapTheme.accent(for: colorScheme)
        Text(text)
            .font(.system(size: 10, weight: .semibold, design: .rounded))
            .tracking(0.2)
            .foregroundStyle(
                onAccent
                    ? Color.white.opacity(0.95)
                    : (emphasized ? accent : Color.secondary.opacity(0.92))
            )
            .padding(.horizontal, 5.5)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(fillStyle(accent: accent))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .strokeBorder(borderStyle(accent: accent), lineWidth: 0.6)
            )
    }

    private func fillStyle(accent: Color) -> Color {
        if onAccent {
            return Color.white.opacity(0.20)
        }
        if emphasized {
            return accent.opacity(colorScheme == .dark ? 0.18 : 0.12)
        }
        return colorScheme == .dark
            ? Color.white.opacity(0.08)
            : Color.black.opacity(0.05)
    }

    private func borderStyle(accent: Color) -> Color {
        if onAccent {
            return Color.white.opacity(0.28)
        }
        if emphasized {
            return accent.opacity(0.36)
        }
        return colorScheme == .dark
            ? Color.white.opacity(0.14)
            : Color.black.opacity(0.10)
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
            let light = Color.primary.opacity(0.028)
            let dark = Color.primary.opacity(0.062)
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

// MARK: - Dynamic-Island Style Floating HUD Toast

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
        let width = max(176, min(440, fittingSize.width + 8))
        let height = max(40, fittingSize.height)

        let screen = NSScreen.screenAtMouseLocation() ?? NSScreen.main
        let visibleFrame = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        let origin = NSPoint(
            x: visibleFrame.midX - width / 2,
            y: visibleFrame.minY + 80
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
                ctx.duration = 0.20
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
    @Environment(\.colorScheme) private var colorScheme
    let message: String
    let symbolName: String

    private var symbolTint: Color {
        if symbolName.contains("triangle") || symbolName.contains("xmark") {
            return ClipSnapTheme.dangerRose
        }
        if symbolName.contains("pin") || symbolName.contains("pause") || symbolName.contains("lock") {
            return ClipSnapTheme.pinAmber
        }
        if symbolName.contains("checkmark") {
            return ClipSnapTheme.emerald
        }
        return ClipSnapTheme.accent(for: colorScheme)
    }

    var body: some View {
        HStack(spacing: 9) {
            ZStack {
                Circle()
                    .fill(symbolTint.opacity(0.16))
                    .frame(width: 22, height: 22)
                Image(systemName: symbolName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(symbolTint)
            }

            Text(message)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
        .padding(.leading, 10)
        .padding(.trailing, 15)
        .padding(.vertical, 8)
        .background(
            ZStack {
                VisualEffectBackground(material: .popover, blendingMode: .behindWindow)
                ClipSnapTheme.windowVeil(for: colorScheme)
            }
            .clipShape(Capsule())
        )
        .overlay(
            Capsule()
                .strokeBorder(ClipSnapTheme.panelRimGradient(for: colorScheme), lineWidth: 0.75)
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
