import AppKit
import Combine
import SwiftUI

public enum CaptureSelectionAction {
    /// User drew annotations in-place (or none) and hit Finish -> final composited image ready to save & copy/paste.
    case finished(image: NSImage, autoPaste: Bool)
    /// User clicked Save PNG directly from capture bar.
    case savePNG(image: NSImage)
    /// User chose to pop out into the full standalone studio window (e.g. for zoom/crop).
    case openStudio(image: NSImage, existingElements: [AnnotationElement])
    case cancel
}

@MainActor
public final class CaptureOverlayWindowController: NSObject {
    private var window: NSWindow?
    private var localKeyMonitor: Any?
    private var onComplete: ((CaptureSelectionAction) -> Void)?

    public func present(
        snapshot: ScreenCaptureSnapshot,
        defaultMosaicStyle: MosaicStyle = .pixelate,
        onComplete: @escaping (CaptureSelectionAction) -> Void
    ) {
        dismiss()
        self.onComplete = onComplete

        let overlayWindow = CaptureKeyableWindow(
            contentRect: snapshot.screenFrame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        overlayWindow.level = .screenSaver
        overlayWindow.isOpaque = true
        overlayWindow.backgroundColor = .black
        overlayWindow.hasShadow = false
        overlayWindow.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let barState = InPlaceCaptureToolbarState(defaultMosaicStyle: defaultMosaicStyle)
        let canvas = CaptureOverlayNSView(snapshot: snapshot, barState: barState) { [weak self] action in
            self?.finish(with: action)
        }
        overlayWindow.contentView = canvas
        overlayWindow.makeKeyAndOrderFront(nil)
        overlayWindow.makeFirstResponder(canvas)
        NSApp.activate(ignoringOtherApps: true)
        NSCursor.crosshair.set()

        self.window = overlayWindow

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self, weak canvas] event in
            guard let self, let canvas else { return event }
            if canvas.isEditingInlineText {
                return event
            }
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            let key = event.charactersIgnoringModifiers?.lowercased() ?? ""

            if event.keyCode == 53 { // Esc
                if barState.activeTool != nil {
                    barState.activeTool = nil
                    canvas.updateToolbarLayout()
                } else {
                    self.finish(with: .cancel)
                }
                return nil
            }
            if flags == .command && key == "z" {
                canvas.undo()
                return nil
            }
            if flags == [.command, .shift] && key == "z" {
                canvas.redo()
                return nil
            }
            if flags == .command && key == "s" {
                canvas.triggerSavePNG()
                return nil
            }
            if flags == .command && key == "c" {
                canvas.triggerFinish(autoPaste: false)
                return nil
            }
            if event.keyCode == 36 || event.keyCode == 76 { // Enter -> instant finish & copy/paste
                canvas.triggerFinish(autoPaste: true)
                return nil
            }
            // Single-letter tool hotkeys once selection exists
            if flags.isEmpty && canvas.hasSelection {
                let inPlaceTools: [AnnotationTool] = [.rectangle, .ellipse, .arrow, .line, .pen, .highlighter, .badge, .symbol, .text, .mosaic]
                if let matched = inPlaceTools.first(where: { $0.shortcutKey.lowercased() == key }) {
                    barState.toggleTool(matched)
                    canvas.updateToolbarLayout()
                    return nil
                }
            }
            return event
        }
    }

    public func dismiss() {
        if let monitor = localKeyMonitor {
            NSEvent.removeMonitor(monitor)
            localKeyMonitor = nil
        }
        NSCursor.arrow.set()
        window?.orderOut(nil)
        window?.contentView = nil
        window = nil
    }

    private func finish(with action: CaptureSelectionAction) {
        let callback = onComplete
        onComplete = nil
        dismiss()
        callback?(action)
    }
}

private final class CaptureKeyableWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

// MARK: - Reactive State for Floating In-Place Annotation Dock

@MainActor
private final class InPlaceCaptureToolbarState: ObservableObject {
    @Published var activeTool: AnnotationTool? = nil
    @Published var selectedColor: AnnotationColor = .redPreset
    @Published var strokePreset: AnnotationStrokePreset = .medium
    @Published var selectedStamp: AnnotationStampSymbol = .check
    @Published var mosaicStyle: MosaicStyle
    @Published var canUndo: Bool = false
    @Published var canRedo: Bool = false
    @Published var nextBadgeNumber: Int = 1

    init(defaultMosaicStyle: MosaicStyle) {
        self.mosaicStyle = defaultMosaicStyle
    }

    func toggleTool(_ tool: AnnotationTool) {
        activeTool = (activeTool == tool) ? nil : tool
    }
}

// MARK: - Interactive Fullscreen Capture + In-Place Annotation Canvas (120fps CoreGraphics)

@MainActor
private final class CaptureOverlayNSView: NSView, NSTextFieldDelegate {
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    private enum DragMode {
        case none
        case creatingSelection(origin: CGPoint)
        case movingSelection(lastPoint: CGPoint)
        case resizingSelection(handle: ResizeHandle)
        case drawingAnnotation(startLocal: CGPoint)

        var isAdjustingGeometry: Bool {
            switch self {
            case .creatingSelection, .movingSelection, .resizingSelection:
                return true
            case .none, .drawingAnnotation:
                return false
            }
        }
    }

    private enum ResizeHandle: CaseIterable {
        case topLeft, topRight, bottomLeft, bottomRight
    }

    private static let accentCGColor = NSColor(srgbRed: 0.33, green: 0.52, blue: 0.99, alpha: 1.0).cgColor

    private let snapshot: ScreenCaptureSnapshot
    private let baseCGImage: CGImage?
    private let barState: InPlaceCaptureToolbarState
    private let onAction: (CaptureSelectionAction) -> Void

    private var selectionRect: CGRect?
    private var cursorPoint: CGPoint = .zero
    private var dragMode: DragMode = .none
    private var trackingArea: NSTrackingArea?
    private var actionBarHost: NSHostingView<InPlaceCaptureToolbarView>?

    // In-place annotations stored in selection-local coordinates (origin = selectionRect.origin)
    private var elements: [AnnotationElement] = []
    private var undoStack: [([AnnotationElement], Int)] = []
    private var redoStack: [([AnnotationElement], Int)] = []
    private var draftElement: AnnotationElement?

    // Cached crop CGImage so 120fps annotation dragging never re-crops the full Retina screen
    private var cachedCropRect: CGRect?
    private var cachedCroppedCG: CGImage?

    // Inline text field inside cutout
    private var inlineTextField: NSTextField?
    private var inlineTextLocalOrigin: CGPoint?
    var isEditingInlineText: Bool { inlineTextField != nil }
    var hasSelection: Bool {
        guard let r = selectionRect?.standardized else { return false }
        return r.width >= 12 && r.height >= 12
    }

    init(
        snapshot: ScreenCaptureSnapshot,
        barState: InPlaceCaptureToolbarState,
        onAction: @escaping (CaptureSelectionAction) -> Void
    ) {
        self.snapshot = snapshot
        self.baseCGImage = snapshot.image.cgImage(forProposedRect: nil, context: nil, hints: nil)
        self.barState = barState
        self.onAction = onAction
        super.init(frame: CGRect(origin: .zero, size: snapshot.screenFrame.size))
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea {
            removeTrackingArea(trackingArea)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.activeAlways, .mouseMoved, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    // MARK: - Actions

    func undo() {
        commitInlineText()
        guard let prev = undoStack.popLast() else { return }
        redoStack.append((elements, barState.nextBadgeNumber))
        elements = prev.0
        barState.nextBadgeNumber = prev.1
        syncUndoFlags()
        needsDisplay = true
    }

    func redo() {
        commitInlineText()
        guard let next = redoStack.popLast() else { return }
        undoStack.append((elements, barState.nextBadgeNumber))
        elements = next.0
        barState.nextBadgeNumber = next.1
        syncUndoFlags()
        needsDisplay = true
    }

    private func pushElement(_ element: AnnotationElement) {
        undoStack.append((elements, barState.nextBadgeNumber))
        redoStack.removeAll()
        elements.append(element)
        if case .badge(_, let num) = element.shape {
            barState.nextBadgeNumber = max(barState.nextBadgeNumber, num + 1)
        }
        syncUndoFlags()
    }

    private func syncUndoFlags() {
        barState.canUndo = !undoStack.isEmpty
        barState.canRedo = !redoStack.isEmpty
    }

    func triggerFinish(autoPaste: Bool) {
        commitInlineText()
        guard let finalImg = renderCompositedSelection() else { return }
        onAction(.finished(image: finalImg, autoPaste: autoPaste))
    }

    func triggerSavePNG() {
        commitInlineText()
        guard let finalImg = renderCompositedSelection() else { return }
        onAction(.savePNG(image: finalImg))
    }

    func triggerOpenStudio() {
        commitInlineText()
        guard let croppedBase = cropSelectedRegion() else { return }
        onAction(.openStudio(image: croppedBase, existingElements: elements))
    }

    // MARK: - 120fps CoreGraphics Drawing

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }

        // 1. Fullscreen frozen capture image
        ctx.saveGState()
        if let baseCGImage {
            ctx.translateBy(x: 0, y: bounds.height)
            ctx.scaleBy(x: 1, y: -1)
            ctx.draw(baseCGImage, in: bounds)
        } else {
            snapshot.image.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: 1.0, respectFlipped: true, hints: nil)
        }
        ctx.restoreGState()

        // 2. Refined obsidian scrim outside selection cutout
        ctx.saveGState()
        let maskPath = CGMutablePath()
        maskPath.addRect(bounds)
        if let rect = selectionRect?.standardized, rect.width >= 2, rect.height >= 2 {
            maskPath.addRect(rect)
        }
        ctx.addPath(maskPath)
        ctx.setFillColor(NSColor(srgbRed: 0.04, green: 0.05, blue: 0.07, alpha: 0.48).cgColor)
        ctx.fillPath(using: .evenOdd)
        ctx.restoreGState()

        if let rect = selectionRect?.standardized, rect.width >= 2, rect.height >= 2 {
            // 3. Draw committed + live draft annotations clipped neatly inside selectionRect
            let croppedCG = cropSelectedCGImage(for: rect)
            ctx.saveGState()
            ctx.clip(to: rect)
            ctx.translateBy(x: rect.minX, y: rect.minY)
            for element in elements {
                AnnotationRenderer.draw(
                    element: element,
                    baseCGImage: croppedCG,
                    baseImageSize: rect.size,
                    in: ctx,
                    isSelected: false
                )
            }
            if let draft = draftElement {
                AnnotationRenderer.draw(
                    element: draft,
                    baseCGImage: croppedCG,
                    baseImageSize: rect.size,
                    in: ctx,
                    isSelected: false
                )
            }
            ctx.restoreGState()

            // 4. Subtle rule-of-thirds composition hairlines while actively framing
            if dragMode.isAdjustingGeometry && rect.width >= 48 && rect.height >= 48 {
                ctx.saveGState()
                ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.20).cgColor)
                ctx.setLineWidth(0.6)
                for i in 1...2 {
                    let x = rect.minX + rect.width * CGFloat(i) / 3
                    let y = rect.minY + rect.height * CGFloat(i) / 3
                    ctx.move(to: CGPoint(x: x, y: rect.minY))
                    ctx.addLine(to: CGPoint(x: x, y: rect.maxY))
                    ctx.move(to: CGPoint(x: rect.minX, y: y))
                    ctx.addLine(to: CGPoint(x: rect.maxX, y: y))
                }
                ctx.strokePath()
                ctx.restoreGState()
            }

            // 5. Dual-stroke high-contrast frame + Leica viewfinder corner L-brackets
            ctx.saveGState()
            ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.42).cgColor)
            ctx.setLineWidth(0.75)
            ctx.stroke(rect.insetBy(dx: 0.5, dy: 0.5))

            ctx.setStrokeColor(Self.accentCGColor)
            ctx.setLineWidth(1.5)
            ctx.stroke(rect)

            if barState.activeTool == nil && elements.isEmpty {
                drawCornerBrackets(in: rect, ctx: ctx)
            }
            ctx.restoreGState()

            // 6. Sculpted Obsidian Dimension & Mode Capsule HUD
            let pxW = Int(round(rect.width * snapshot.scaleFactor))
            let pxH = Int(round(rect.height * snapshot.scaleFactor))
            let subtitle: String
            if let tool = barState.activeTool {
                subtitle = "\(tool.title) (\(tool.shortcutKey))"
            } else if elements.isEmpty {
                subtitle = "双击速截"
            } else {
                subtitle = "\(elements.count) 处标注"
            }
            drawHUDCapsule(
                primary: "\(pxW) × \(pxH)",
                secondary: subtitle,
                near: CGPoint(x: rect.minX, y: max(12, rect.minY - 34)),
                in: ctx
            )
        } else {
            // Dual-contrast precision crosshair before selection begins
            ctx.saveGState()
            ctx.setStrokeColor(NSColor.black.withAlphaComponent(0.28).cgColor)
            ctx.setLineWidth(1.5)
            ctx.move(to: CGPoint(x: 0, y: cursorPoint.y))
            ctx.addLine(to: CGPoint(x: bounds.width, y: cursorPoint.y))
            ctx.move(to: CGPoint(x: cursorPoint.x, y: 0))
            ctx.addLine(to: CGPoint(x: cursorPoint.x, y: bounds.height))
            ctx.strokePath()

            ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.48).cgColor)
            ctx.setLineWidth(0.75)
            ctx.move(to: CGPoint(x: 0, y: cursorPoint.y))
            ctx.addLine(to: CGPoint(x: bounds.width, y: cursorPoint.y))
            ctx.move(to: CGPoint(x: cursorPoint.x, y: 0))
            ctx.addLine(to: CGPoint(x: cursorPoint.x, y: bounds.height))
            ctx.strokePath()
            ctx.restoreGState()

            let coordX = Int(round(cursorPoint.x * snapshot.scaleFactor))
            let coordY = Int(round(cursorPoint.y * snapshot.scaleFactor))
            drawHUDCapsule(
                primary: "\(coordX), \(coordY)",
                secondary: "拖拽框选 · 松手即标注 · Esc 取消",
                near: CGPoint(
                    x: min(bounds.width - 310, cursorPoint.x + 16),
                    y: min(bounds.height - 44, cursorPoint.y + 18)
                ),
                in: ctx
            )
        }
    }

    private func drawCornerBrackets(in rect: CGRect, ctx: CGContext) {
        let arm = min(12, max(6, min(rect.width, rect.height) * 0.22))
        let corners: [(CGPoint, CGFloat, CGFloat)] = [
            (CGPoint(x: rect.minX, y: rect.minY), 1, 1),
            (CGPoint(x: rect.maxX, y: rect.minY), -1, 1),
            (CGPoint(x: rect.minX, y: rect.maxY), 1, -1),
            (CGPoint(x: rect.maxX, y: rect.maxY), -1, -1)
        ]

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: 1), blur: 2.5, color: NSColor.black.withAlphaComponent(0.45).cgColor)
        ctx.setStrokeColor(NSColor.white.cgColor)
        ctx.setLineWidth(2.6)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        for (pt, sx, sy) in corners {
            ctx.move(to: CGPoint(x: pt.x + sx * arm, y: pt.y))
            ctx.addLine(to: pt)
            ctx.addLine(to: CGPoint(x: pt.x, y: pt.y + sy * arm))
        }
        ctx.strokePath()
        ctx.restoreGState()
    }

    private func drawHUDCapsule(primary: String, secondary: String, near origin: CGPoint, in ctx: CGContext) {
        let primaryStr = primary as NSString
        let secondaryStr = ("  ·  " + secondary) as NSString

        let primaryAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 11, weight: .semibold),
            .foregroundColor: NSColor.white
        ]
        let secondaryAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11, weight: .medium),
            .foregroundColor: NSColor(white: 0.82, alpha: 1.0)
        ]

        let pSize = primaryStr.size(withAttributes: primaryAttrs)
        let sSize = secondaryStr.size(withAttributes: secondaryAttrs)
        let height: CGFloat = 25
        let dotSpace: CGFloat = 14
        let totalWidth = 12 + dotSpace + pSize.width + sSize.width + 12
        let pillRect = CGRect(
            x: max(10, min(bounds.width - totalWidth - 10, origin.x)),
            y: origin.y,
            width: totalWidth,
            height: height
        )

        ctx.saveGState()
        let path = CGPath(roundedRect: pillRect, cornerWidth: height / 2, cornerHeight: height / 2, transform: nil)
        ctx.setShadow(offset: CGSize(width: 0, height: 2), blur: 6, color: NSColor.black.withAlphaComponent(0.35).cgColor)
        ctx.setFillColor(NSColor(srgbRed: 0.07, green: 0.08, blue: 0.11, alpha: 0.86).cgColor)
        ctx.addPath(path)
        ctx.fillPath()

        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.20).cgColor)
        ctx.setLineWidth(0.75)
        ctx.addPath(path)
        ctx.strokePath()

        // Jewel indicator dot
        let dotRect = CGRect(x: pillRect.minX + 11, y: pillRect.midY - 3, width: 6, height: 6)
        ctx.setFillColor(Self.accentCGColor)
        ctx.fillEllipse(in: dotRect)
        ctx.restoreGState()

        let textX = pillRect.minX + 11 + dotSpace
        primaryStr.draw(
            at: CGPoint(x: textX, y: pillRect.midY - pSize.height / 2),
            withAttributes: primaryAttrs
        )
        secondaryStr.draw(
            at: CGPoint(x: textX + pSize.width, y: pillRect.midY - sSize.height / 2),
            withAttributes: secondaryAttrs
        )
    }

    // MARK: - Mouse Handling

    override func mouseMoved(with event: NSEvent) {
        cursorPoint = convert(event.locationInWindow, from: nil)
        if selectionRect == nil {
            NSCursor.crosshair.set()
            needsDisplay = true
        } else if barState.activeTool != nil, let rect = selectionRect, rect.contains(cursorPoint) {
            NSCursor.crosshair.set()
        } else {
            NSCursor.arrow.set()
        }
    }

    override func mouseDown(with event: NSEvent) {
        if inlineTextField != nil {
            commitInlineText()
        }

        let pt = convert(event.locationInWindow, from: nil)
        cursorPoint = pt

        // If an in-place annotation tool is active & click is inside selection, draw directly
        if let activeTool = barState.activeTool, let rect = selectionRect?.standardized, rect.contains(pt) {
            let localPt = CGPoint(x: pt.x - rect.minX, y: pt.y - rect.minY)
            beginInPlaceAnnotation(tool: activeTool, at: localPt, in: rect)
            return
        }

        // Double-click inside selection with no tool active -> quick finish & paste
        if event.clickCount == 2, barState.activeTool == nil, let rect = selectionRect, rect.contains(pt) {
            triggerFinish(autoPaste: true)
            return
        }

        // Only allow re-selecting/moving/resizing when not actively annotating
        guard elements.isEmpty else { return }

        hideActionBar()

        if let rect = selectionRect?.standardized {
            if let handle = hitHandle(at: pt, in: rect) {
                dragMode = .resizingSelection(handle: handle)
                return
            }
            if rect.contains(pt) {
                dragMode = .movingSelection(lastPoint: pt)
                return
            }
        }

        selectionRect = CGRect(origin: pt, size: .zero)
        dragMode = .creatingSelection(origin: pt)
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        cursorPoint = pt

        switch dragMode {
        case .creatingSelection(let origin):
            selectionRect = CGRect(
                x: min(origin.x, pt.x),
                y: min(origin.y, pt.y),
                width: abs(pt.x - origin.x),
                height: abs(pt.y - origin.y)
            ).intersection(bounds)

        case .movingSelection(let last):
            if let rect = selectionRect {
                var moved = rect.offsetBy(dx: pt.x - last.x, dy: pt.y - last.y)
                moved.origin.x = max(0, min(bounds.width - moved.width, moved.origin.x))
                moved.origin.y = max(0, min(bounds.height - moved.height, moved.origin.y))
                selectionRect = moved
                dragMode = .movingSelection(lastPoint: pt)
            }

        case .resizingSelection(let handle):
            if var rect = selectionRect?.standardized {
                switch handle {
                case .topLeft:
                    let maxX = rect.maxX, maxY = rect.maxY
                    rect = CGRect(x: min(pt.x, maxX - 16), y: min(pt.y, maxY - 16), width: max(16, maxX - pt.x), height: max(16, maxY - pt.y))
                case .topRight:
                    let minX = rect.minX, maxY = rect.maxY
                    rect = CGRect(x: minX, y: min(pt.y, maxY - 16), width: max(16, pt.x - minX), height: max(16, maxY - pt.y))
                case .bottomLeft:
                    let maxX = rect.maxX, minY = rect.minY
                    rect = CGRect(x: min(pt.x, maxX - 16), y: minY, width: max(16, maxX - pt.x), height: max(16, pt.y - minY))
                case .bottomRight:
                    let minX = rect.minX, minY = rect.minY
                    rect = CGRect(x: minX, y: minY, width: max(16, pt.x - minX), height: max(16, pt.y - minY))
                }
                selectionRect = rect.intersection(bounds)
            }

        case .drawingAnnotation(let startLocal):
            guard let rect = selectionRect?.standardized, let tool = barState.activeTool else { return }
            let localPt = CGPoint(
                x: max(0, min(rect.width, pt.x - rect.minX)),
                y: max(0, min(rect.height, pt.y - rect.minY))
            )
            updateInPlaceDraft(tool: tool, start: startLocal, current: localPt)

        case .none:
            break
        }

        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        switch dragMode {
        case .drawingAnnotation:
            if let draft = draftElement {
                draftElement = nil
                if isSignificantInPlace(draft) {
                    pushElement(draft)
                }
            }
            dragMode = .none
            needsDisplay = true

        case .creatingSelection, .movingSelection, .resizingSelection:
            dragMode = .none
            if let rect = selectionRect?.standardized, rect.width >= 16, rect.height >= 16 {
                showActionBar(below: rect)
            } else {
                selectionRect = nil
                hideActionBar()
            }
            needsDisplay = true

        case .none:
            break
        }
    }

    // MARK: - In-Place Annotation Primitives

    private func beginInPlaceAnnotation(tool: AnnotationTool, at localPt: CGPoint, in rect: CGRect) {
        switch tool {
        case .badge:
            let elem = AnnotationElement(
                shape: .badge(center: localPt, number: barState.nextBadgeNumber),
                color: barState.selectedColor,
                lineWidth: barState.strokePreset.lineWidth
            )
            pushElement(elem)
            needsDisplay = true

        case .symbol:
            let elem = AnnotationElement(
                shape: .symbol(
                    center: localPt,
                    glyph: barState.selectedStamp.rawValue,
                    fontSize: max(26, barState.strokePreset.fontSize * 1.45)
                ),
                color: barState.selectedColor,
                lineWidth: barState.strokePreset.lineWidth
            )
            pushElement(elem)
            needsDisplay = true

        case .text:
            beginInlineText(at: localPt, in: rect)

        case .pen:
            draftElement = AnnotationElement(
                shape: .pen(points: [localPt]),
                color: barState.selectedColor,
                lineWidth: barState.strokePreset.lineWidth
            )
            dragMode = .drawingAnnotation(startLocal: localPt)
            needsDisplay = true

        case .highlighter:
            draftElement = AnnotationElement(
                shape: .highlighter(points: [localPt]),
                color: barState.selectedColor,
                lineWidth: barState.strokePreset.lineWidth
            )
            dragMode = .drawingAnnotation(startLocal: localPt)
            needsDisplay = true

        case .rectangle, .ellipse, .arrow, .line, .mosaic:
            updateInPlaceDraft(tool: tool, start: localPt, current: localPt)
            dragMode = .drawingAnnotation(startLocal: localPt)
            needsDisplay = true

        default:
            break
        }
    }

    private func updateInPlaceDraft(tool: AnnotationTool, start: CGPoint, current: CGPoint) {
        switch tool {
        case .pen:
            if var d = draftElement, case .pen(var pts) = d.shape {
                if let last = pts.last, hypot(current.x - last.x, current.y - last.y) >= 1.5 {
                    pts.append(current)
                    d.shape = .pen(points: pts)
                    draftElement = d
                }
            }
        case .highlighter:
            if var d = draftElement, case .highlighter(var pts) = d.shape {
                if let last = pts.last, hypot(current.x - last.x, current.y - last.y) >= 1.5 {
                    pts.append(current)
                    d.shape = .highlighter(points: pts)
                    draftElement = d
                }
            }
        case .rectangle:
            draftElement = AnnotationElement(shape: .rectangle(rect: rectFrom(start, current)), color: barState.selectedColor, lineWidth: barState.strokePreset.lineWidth)
        case .ellipse:
            draftElement = AnnotationElement(shape: .ellipse(rect: rectFrom(start, current)), color: barState.selectedColor, lineWidth: barState.strokePreset.lineWidth)
        case .arrow:
            draftElement = AnnotationElement(shape: .arrow(start: start, end: current), color: barState.selectedColor, lineWidth: barState.strokePreset.lineWidth)
        case .line:
            draftElement = AnnotationElement(shape: .line(start: start, end: current), color: barState.selectedColor, lineWidth: barState.strokePreset.lineWidth)
        case .mosaic:
            draftElement = AnnotationElement(shape: .mosaic(rect: rectFrom(start, current), style: barState.mosaicStyle, intensity: 14), color: barState.selectedColor, lineWidth: barState.strokePreset.lineWidth)
        default:
            break
        }
    }

    private func rectFrom(_ a: CGPoint, _ b: CGPoint) -> CGRect {
        CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(b.x - a.x), height: abs(b.y - a.y))
    }

    private func isSignificantInPlace(_ element: AnnotationElement) -> Bool {
        switch element.shape {
        case .rectangle(let r), .ellipse(let r), .mosaic(let r, _, _):
            return r.width >= 4 || r.height >= 4
        case .arrow(let s, let e), .line(let s, let e):
            return hypot(e.x - s.x, e.y - s.y) >= 4
        case .pen(let pts), .highlighter(let pts):
            return !pts.isEmpty
        default:
            return true
        }
    }

    private func beginInlineText(at localPt: CGPoint, in rect: CGRect) {
        commitInlineText()
        let fontSize = barState.strokePreset.fontSize
        let viewOrigin = CGPoint(x: rect.minX + localPt.x, y: rect.minY + localPt.y)
        let field = NSTextField(frame: CGRect(x: viewOrigin.x - 4, y: viewOrigin.y - 4, width: 220, height: max(30, fontSize + 14)))
        field.font = NSFont.systemFont(ofSize: fontSize, weight: .semibold)
        field.textColor = barState.selectedColor.nsColor
        field.backgroundColor = NSColor(srgbRed: 0.08, green: 0.09, blue: 0.12, alpha: 0.80)
        field.drawsBackground = true
        field.isBordered = true
        field.focusRingType = .none
        field.placeholderString = "输入文字，回车确认…"
        field.delegate = self

        addSubview(field)
        window?.makeFirstResponder(field)
        inlineTextField = field
        inlineTextLocalOrigin = localPt
    }

    private func commitInlineText() {
        guard let field = inlineTextField, let origin = inlineTextLocalOrigin else { return }
        let text = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        field.removeFromSuperview()
        inlineTextField = nil
        inlineTextLocalOrigin = nil

        if !text.isEmpty {
            let elem = AnnotationElement(
                shape: .text(origin: origin, content: text, fontSize: barState.strokePreset.fontSize, hasBackdrop: true),
                color: barState.selectedColor,
                lineWidth: barState.strokePreset.lineWidth
            )
            pushElement(elem)
            needsDisplay = true
        }
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        if commandSelector == #selector(NSResponder.insertNewline(_:)) {
            commitInlineText()
            return true
        }
        if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
            inlineTextField?.removeFromSuperview()
            inlineTextField = nil
            inlineTextLocalOrigin = nil
            return true
        }
        return false
    }

    // MARK: - Selection Geometry & Floating Glass Dock

    private func point(for handle: ResizeHandle, in rect: CGRect) -> CGPoint {
        switch handle {
        case .topLeft: return CGPoint(x: rect.minX, y: rect.minY)
        case .topRight: return CGPoint(x: rect.maxX, y: rect.minY)
        case .bottomLeft: return CGPoint(x: rect.minX, y: rect.maxY)
        case .bottomRight: return CGPoint(x: rect.maxX, y: rect.maxY)
        }
    }

    private func hitHandle(at pt: CGPoint, in rect: CGRect) -> ResizeHandle? {
        for handle in ResizeHandle.allCases {
            let hp = point(for: handle, in: rect)
            if hypot(pt.x - hp.x, pt.y - hp.y) <= 13 {
                return handle
            }
        }
        return nil
    }

    func updateToolbarLayout() {
        guard let rect = selectionRect?.standardized, actionBarHost != nil else { return }
        positionActionBar(below: rect)
        needsDisplay = true
    }

    private func showActionBar(below rect: CGRect) {
        hideActionBar()
        let bar = InPlaceCaptureToolbarView(
            state: barState,
            onLayoutNeedsUpdate: { [weak self] in
                DispatchQueue.main.async {
                    self?.updateToolbarLayout()
                }
            },
            onUndo: { [weak self] in self?.undo() },
            onRedo: { [weak self] in self?.redo() },
            onOpenStudio: { [weak self] in self?.triggerOpenStudio() },
            onSavePNG: { [weak self] in self?.triggerSavePNG() },
            onCancel: { [weak self] in self?.onAction(.cancel) },
            onFinish: { [weak self] in self?.triggerFinish(autoPaste: true) }
        )
        let host = NSHostingView(rootView: bar)
        addSubview(host)
        actionBarHost = host
        positionActionBar(below: rect)
        NSCursor.arrow.set()
    }

    private func positionActionBar(below rect: CGRect) {
        guard let host = actionBarHost else { return }
        host.layoutSubtreeIfNeeded()
        let fitting = host.fittingSize
        let x = max(12, min(bounds.width - fitting.width - 12, rect.maxX - fitting.width))
        let preferredY = rect.maxY + 11
        let y: CGFloat
        if preferredY + fitting.height + 12 <= bounds.height {
            y = preferredY
        } else if rect.minY - fitting.height - 11 >= 12 {
            y = rect.minY - fitting.height - 11
        } else {
            y = max(12, bounds.height - fitting.height - 16)
        }
        host.frame = CGRect(x: x, y: y, width: fitting.width, height: fitting.height)
    }

    private func hideActionBar() {
        actionBarHost?.removeFromSuperview()
        actionBarHost = nil
    }

    // MARK: - Cropping & Full-Resolution Retina Compositing

    private func cropSelectedCGImage(for rect: CGRect) -> CGImage? {
        if let cachedCropRect, cachedCropRect == rect, let cachedCroppedCG {
            return cachedCroppedCG
        }
        guard let cg = baseCGImage, bounds.width > 0, bounds.height > 0 else { return nil }
        let scaleX = CGFloat(cg.width) / bounds.width
        let scaleY = CGFloat(cg.height) / bounds.height
        let pixelRect = CGRect(
            x: floor(rect.origin.x * scaleX),
            y: floor(rect.origin.y * scaleY),
            width: ceil(rect.width * scaleX),
            height: ceil(rect.height * scaleY)
        )
        let result = cg.cropping(to: pixelRect)
        cachedCropRect = rect
        cachedCroppedCG = result
        return result
    }

    private func cropSelectedRegion() -> NSImage? {
        guard let rect = selectionRect?.standardized, rect.width >= 4, rect.height >= 4 else { return nil }
        guard let croppedCG = cropSelectedCGImage(for: rect) else { return snapshot.image }
        return NSImage(cgImage: croppedCG, size: rect.size)
    }

    private func renderCompositedSelection() -> NSImage? {
        guard let croppedBase = cropSelectedRegion() else { return nil }
        guard !elements.isEmpty else { return croppedBase }

        let doc = AnnotationDocument(baseImage: croppedBase)
        for element in elements {
            doc.addElement(element)
        }
        return AnnotationRenderer.renderFinalImage(from: doc)
    }
}

// MARK: - Sculpted Floating Glass In-Place Annotation Dock

private struct InPlaceCaptureToolbarView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var state: InPlaceCaptureToolbarState
    let onLayoutNeedsUpdate: () -> Void
    let onUndo: () -> Void
    let onRedo: () -> Void
    let onOpenStudio: () -> Void
    let onSavePNG: () -> Void
    let onCancel: () -> Void
    let onFinish: () -> Void

    private let shapeTools: [AnnotationTool] = [.rectangle, .ellipse, .arrow]
    private let freehandTools: [AnnotationTool] = [.pen, .highlighter]
    private let markTools: [AnnotationTool] = [.badge, .symbol, .text, .mosaic]

    var body: some View {
        let accent = ClipSnapTheme.accent(for: colorScheme)

        VStack(alignment: .trailing, spacing: 7) {
            // Primary Floating Dock
            HStack(spacing: 4) {
                toolCluster(shapeTools)
                dockDivider
                toolCluster(freehandTools)
                dockDivider
                toolCluster(markTools)
                dockDivider

                HStack(spacing: 2) {
                    CaptureDockUtilityButton(symbol: "arrow.uturn.backward", enabled: state.canUndo, help: "撤销 (⌘Z)", action: onUndo)
                    CaptureDockUtilityButton(symbol: "arrow.uturn.forward", enabled: state.canRedo, help: "重做 (⇧⌘Z)", action: onRedo)
                    CaptureDockUtilityButton(symbol: "arrow.up.left.and.arrow.down.right", enabled: true, help: "打开独立大画板（支持二次拖动与裁剪）", action: onOpenStudio)
                    CaptureDockUtilityButton(symbol: "square.and.arrow.down", enabled: true, help: "保存 PNG 文件 (⌘S)", action: onSavePNG)
                }

                dockDivider

                Button(action: onCancel) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 27, height: 27)
                        .background(Circle().fill(Color.primary.opacity(0.08)))
                }
                .buttonStyle(.plain)
                .help("取消截图 (Esc)")

                Button(action: onFinish) {
                    HStack(spacing: 4.5) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .bold))
                        Text("完成")
                            .font(.system(size: 12, weight: .semibold))
                        Text("↵")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .opacity(0.85)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .frame(height: 28)
                    .background(
                        Capsule()
                            .fill(ClipSnapTheme.primaryPillGradient)
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(Color.white.opacity(0.28), lineWidth: 0.6)
                    )
                }
                .buttonStyle(.plain)
                .help("完成标注并写入剪贴板粘贴 (↵)")
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(
                ZStack {
                    VisualEffectBackground(material: .popover, blendingMode: .withinWindow)
                    ClipSnapTheme.windowVeil(for: colorScheme)
                }
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(ClipSnapTheme.panelRimGradient(for: colorScheme), lineWidth: 0.85)
            )
            .shadow(color: Color.black.opacity(0.28), radius: 14, y: 5)

            // Secondary Contextual Inspector Strip
            if let tool = state.activeTool {
                HStack(spacing: 10) {
                    HStack(spacing: 5) {
                        Image(systemName: tool.sfSymbolName)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(accent)
                        Text(tool.title)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.primary)
                    }

                    dockDivider

                    if tool.supportsColorPicker {
                        HStack(spacing: 5) {
                            ForEach(AnnotationColor.presets) { preset in
                                let isSelected = state.selectedColor == preset
                                Button {
                                    state.selectedColor = preset
                                } label: {
                                    Circle()
                                        .fill(preset.swiftUIColor)
                                        .frame(width: 15, height: 15)
                                        .overlay(
                                            Circle()
                                                .strokeBorder(Color.primary.opacity(0.22), lineWidth: 0.6)
                                        )
                                        .padding(2)
                                        .overlay(
                                            Circle()
                                                .strokeBorder(isSelected ? accent : Color.clear, lineWidth: 1.7)
                                        )
                                }
                                .buttonStyle(.plain)
                                .help(preset.name)
                            }
                        }
                    }

                    if tool.supportsStrokeWidth {
                        HStack(spacing: 2) {
                            ForEach(AnnotationStrokePreset.allCases) { preset in
                                let active = state.strokePreset == preset
                                Button {
                                    state.strokePreset = preset
                                } label: {
                                    HStack(spacing: 4) {
                                        Circle()
                                            .fill(active ? accent : Color.secondary.opacity(0.7))
                                            .frame(width: dotDiameter(for: preset), height: dotDiameter(for: preset))
                                        Text(preset.rawValue)
                                            .font(.system(size: 10.5, weight: active ? .semibold : .medium))
                                            .foregroundStyle(active ? accent : Color.secondary)
                                    }
                                    .padding(.horizontal, 7)
                                    .frame(height: 22)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(active ? accent.opacity(0.15) : Color.clear)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(2)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(ClipSnapTheme.recessedTrackFill(for: colorScheme))
                        )
                    }

                    if tool == .symbol {
                        HStack(spacing: 3) {
                            ForEach(AnnotationStampSymbol.allCases) { stamp in
                                let active = state.selectedStamp == stamp
                                Button {
                                    state.selectedStamp = stamp
                                } label: {
                                    Text(stamp.rawValue)
                                        .font(.system(size: 13))
                                        .frame(width: 24, height: 22)
                                        .background(
                                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                                .fill(active ? accent.opacity(0.20) : Color.clear)
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                                .strokeBorder(active ? accent.opacity(0.5) : Color.clear, lineWidth: 0.75)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if tool == .mosaic {
                        HStack(spacing: 2) {
                            ForEach(MosaicStyle.allCases) { style in
                                let active = state.mosaicStyle == style
                                Button {
                                    state.mosaicStyle = style
                                } label: {
                                    Text(style.rawValue)
                                        .font(.system(size: 11, weight: active ? .semibold : .medium))
                                        .foregroundStyle(active ? accent : Color.secondary)
                                        .padding(.horizontal, 9)
                                        .frame(height: 22)
                                        .background(
                                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                                .fill(active ? accent.opacity(0.16) : Color.clear)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(2)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(ClipSnapTheme.recessedTrackFill(for: colorScheme))
                        )
                    }

                    if tool == .badge {
                        HStack(spacing: 6) {
                            Text("当前 #\(state.nextBadgeNumber)")
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundStyle(.secondary)
                            if state.nextBadgeNumber > 1 {
                                Button {
                                    state.nextBadgeNumber = 1
                                } label: {
                                    Text("归 1")
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundStyle(accent)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(accent.opacity(0.14)))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(
                    ZStack {
                        VisualEffectBackground(material: .popover, blendingMode: .withinWindow)
                        ClipSnapTheme.windowVeil(for: colorScheme)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(ClipSnapTheme.panelRimGradient(for: colorScheme), lineWidth: 0.75)
                )
                .shadow(color: Color.black.opacity(0.22), radius: 10, y: 4)
            }
        }
    }

    private func toolCluster(_ tools: [AnnotationTool]) -> some View {
        HStack(spacing: 2) {
            ForEach(tools) { tool in
                CaptureDockToolButton(
                    tool: tool,
                    isActive: state.activeTool == tool
                ) {
                    state.toggleTool(tool)
                    onLayoutNeedsUpdate()
                }
            }
        }
    }

    private var dockDivider: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.12))
            .frame(width: 0.75, height: 16)
            .padding(.horizontal, 3)
    }

    private func dotDiameter(for preset: AnnotationStrokePreset) -> CGFloat {
        switch preset {
        case .thin: return 3.5
        case .medium: return 5.5
        case .thick: return 8.0
        }
    }
}

private struct CaptureDockToolButton: View {
    let tool: AnnotationTool
    let isActive: Bool
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: tool.sfSymbolName)
                .font(.system(size: 13, weight: isActive ? .semibold : .medium))
                .foregroundStyle(isActive ? Color.white : (isHovered ? Color.primary : Color.primary.opacity(0.86)))
                .frame(width: 28, height: 28)
                .background {
                    if isActive {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(ClipSnapTheme.primaryPillGradient)
                    } else if isHovered {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.primary.opacity(0.08))
                    }
                }
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help("\(tool.title) (\(tool.shortcutKey))")
    }
}

private struct CaptureDockUtilityButton: View {
    let symbol: String
    let enabled: Bool
    let help: String
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(enabled ? Color.primary.opacity(0.88) : Color.secondary.opacity(0.32))
                .frame(width: 27, height: 27)
                .background(
                    RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                        .fill((enabled && isHovered) ? Color.primary.opacity(0.08) : Color.clear)
                )
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .onHover { isHovered = $0 }
        .help(help)
    }
}
