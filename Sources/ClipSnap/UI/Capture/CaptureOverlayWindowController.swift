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
                    canvas.needsDisplay = true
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

// MARK: - Reactive State for Floating In-Place Annotation Bar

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

// MARK: - Interactive Fullscreen Capture + In-Place Annotation Canvas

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
    }

    private enum ResizeHandle: CaseIterable {
        case topLeft, topRight, bottomLeft, bottomRight
    }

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

    // Cached crop CGImage so 120fps annotation dragging does not re-crop the full Retina screen every frame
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

    // MARK: - Drawing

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

        // 2. Dim outside selection
        ctx.saveGState()
        let maskPath = CGMutablePath()
        maskPath.addRect(bounds)
        if let rect = selectionRect?.standardized, rect.width >= 2, rect.height >= 2 {
            maskPath.addRect(rect)
        }
        ctx.addPath(maskPath)
        ctx.setFillColor(NSColor.black.withAlphaComponent(0.46).cgColor)
        ctx.fillPath(using: .evenOdd)
        ctx.restoreGState()

        if let rect = selectionRect?.standardized, rect.width >= 2, rect.height >= 2 {
            // 3. Draw committed + live draft in-place annotations clipped neatly inside selectionRect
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

            // 4. Crisp accent border & handles (handles shown only before entering drawing mode)
            ctx.saveGState()
            ctx.setStrokeColor(NSColor.controlAccentColor.cgColor)
            ctx.setLineWidth(1.8)
            ctx.stroke(rect)

            if barState.activeTool == nil && elements.isEmpty {
                for handle in ResizeHandle.allCases {
                    let pt = point(for: handle, in: rect)
                    let hRect = CGRect(x: pt.x - 4.5, y: pt.y - 4.5, width: 9, height: 9)
                    ctx.setFillColor(NSColor.white.cgColor)
                    ctx.fillEllipse(in: hRect)
                    ctx.setStrokeColor(NSColor.controlAccentColor.cgColor)
                    ctx.setLineWidth(1.5)
                    ctx.strokeEllipse(in: hRect)
                }
            }
            ctx.restoreGState()

            // 5. Pixel dimension pill above selection
            let pxW = Int(round(rect.width * snapshot.scaleFactor))
            let pxH = Int(round(rect.height * snapshot.scaleFactor))
            let modeHint = barState.activeTool.map { " · \($0.title)" } ?? ""
            drawPill(
                text: "\(pxW) × \(pxH) px\(modeHint)",
                near: CGPoint(x: rect.minX, y: max(12, rect.minY - 30)),
                in: ctx
            )
        } else {
            // Fullscreen crosshair before selection starts
            ctx.saveGState()
            ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.36).cgColor)
            ctx.setLineWidth(0.75)
            ctx.move(to: CGPoint(x: 0, y: cursorPoint.y))
            ctx.addLine(to: CGPoint(x: bounds.width, y: cursorPoint.y))
            ctx.move(to: CGPoint(x: cursorPoint.x, y: 0))
            ctx.addLine(to: CGPoint(x: cursorPoint.x, y: bounds.height))
            ctx.strokePath()
            ctx.restoreGState()

            drawPill(
                text: "拖动框选截图 · 松手即可原地画标注 · Esc 取消",
                near: CGPoint(
                    x: min(bounds.width - 280, cursorPoint.x + 16),
                    y: min(bounds.height - 40, cursorPoint.y + 18)
                ),
                in: ctx
            )
        }
    }

    private func drawPill(text: String, near origin: CGPoint, in ctx: CGContext) {
        let nsStr = text as NSString
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 11.5, weight: .medium),
            .foregroundColor: NSColor.white
        ]
        let size = nsStr.size(withAttributes: attrs)
        let pillRect = CGRect(x: origin.x, y: origin.y, width: size.width + 18, height: size.height + 10)

        ctx.saveGState()
        ctx.setFillColor(NSColor.black.withAlphaComponent(0.78).cgColor)
        let path = CGPath(roundedRect: pillRect, cornerWidth: 6, cornerHeight: 6, transform: nil)
        ctx.addPath(path)
        ctx.fillPath()
        ctx.restoreGState()

        nsStr.draw(at: CGPoint(x: pillRect.minX + 9, y: pillRect.minY + 5), withAttributes: attrs)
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

        // If an in-place annotation tool is active & click is inside selection, draw directly!
        if let activeTool = barState.activeTool, let rect = selectionRect?.standardized, rect.contains(pt) {
            let localPt = CGPoint(x: pt.x - rect.minX, y: pt.y - rect.minY)
            beginInPlaceAnnotation(tool: activeTool, at: localPt, in: rect)
            return
        }

        // Double-click inside selection with no tool active -> quick finish & copy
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
        let field = NSTextField(frame: CGRect(x: viewOrigin.x - 4, y: viewOrigin.y - 4, width: 210, height: max(30, fontSize + 14)))
        field.font = NSFont.systemFont(ofSize: fontSize, weight: .semibold)
        field.textColor = barState.selectedColor.nsColor
        field.backgroundColor = NSColor.black.withAlphaComponent(0.72)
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

    // MARK: - Selection Geometry & Floating Glass Toolbar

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
            if hypot(pt.x - hp.x, pt.y - hp.y) <= 12 {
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
        let preferredY = rect.maxY + 10
        let y: CGFloat
        if preferredY + fitting.height + 12 <= bounds.height {
            y = preferredY
        } else if rect.minY - fitting.height - 10 >= 12 {
            y = rect.minY - fitting.height - 10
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

// MARK: - Floating Glass In-Place Annotation Bar (Snipaste / WeChat Style)

private struct InPlaceCaptureToolbarView: View {
    @ObservedObject var state: InPlaceCaptureToolbarState
    let onLayoutNeedsUpdate: () -> Void
    let onUndo: () -> Void
    let onRedo: () -> Void
    let onOpenStudio: () -> Void
    let onSavePNG: () -> Void
    let onCancel: () -> Void
    let onFinish: () -> Void

    private let quickTools: [AnnotationTool] = [
        .rectangle, .ellipse, .arrow, .pen, .highlighter, .badge, .symbol, .text, .mosaic
    ]

    var body: some View {
        VStack(alignment: .trailing, spacing: 6) {
            // Primary Floating Action & Tool Bar
            HStack(spacing: 4) {
                ForEach(quickTools) { tool in
                    let active = state.activeTool == tool
                    Button {
                        state.toggleTool(tool)
                        onLayoutNeedsUpdate()
                    } label: {
                        Image(systemName: tool.sfSymbolName)
                            .font(.system(size: 13, weight: active ? .bold : .medium))
                            .foregroundStyle(active ? Color.white : Color.primary)
                            .frame(width: 28, height: 28)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(active ? Color.accentColor : Color.clear)
                            )
                    }
                    .buttonStyle(.plain)
                    .help("\(tool.title) (\(tool.shortcutKey))")
                }

                Divider().frame(height: 18).padding(.horizontal, 2)

                barUtility("arrow.uturn.backward", enabled: state.canUndo, help: "撤销 (⌘Z)", action: onUndo)
                barUtility("arrow.uturn.forward", enabled: state.canRedo, help: "重做 (⇧⌘Z)", action: onRedo)
                barUtility("arrow.up.left.and.arrow.down.right", enabled: true, help: "展开大画布（支持裁剪/缩放）", action: onOpenStudio)
                barUtility("square.and.arrow.down", enabled: true, help: "保存 PNG (⌘S)", action: onSavePNG)

                Divider().frame(height: 18).padding(.horizontal, 2)

                Button(action: onCancel) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(Color.primary.opacity(0.08)))
                }
                .buttonStyle(.plain)
                .help("取消 (Esc)")

                Button(action: onFinish) {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11.5, weight: .bold))
                        Text("完成")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                            .fill(Color.accentColor)
                    )
                }
                .buttonStyle(.plain)
                .help("完成标注并写入剪贴板 (↵)")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                VisualEffectBackground(material: .hudWindow, blendingMode: .withinWindow)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.75)
            )
            .shadow(color: Color.black.opacity(0.32), radius: 12, y: 4)

            // Secondary Contextual Mini-Strip (only shown when a tool is active)
            if let tool = state.activeTool {
                HStack(spacing: 10) {
                    if tool.supportsColorPicker {
                        HStack(spacing: 5) {
                            ForEach(AnnotationColor.presets) { preset in
                                Button {
                                    state.selectedColor = preset
                                } label: {
                                    Circle()
                                        .fill(preset.swiftUIColor)
                                        .frame(width: 15, height: 15)
                                        .padding(2)
                                        .overlay(
                                            Circle().strokeBorder(
                                                state.selectedColor == preset ? Color.accentColor : Color.primary.opacity(0.2),
                                                lineWidth: state.selectedColor == preset ? 1.8 : 0.6
                                            )
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if tool.supportsStrokeWidth {
                        HStack(spacing: 3) {
                            ForEach(AnnotationStrokePreset.allCases) { preset in
                                Button {
                                    state.strokePreset = preset
                                } label: {
                                    Text(preset.rawValue)
                                        .font(.system(size: 10.5, weight: state.strokePreset == preset ? .bold : .regular))
                                        .foregroundStyle(state.strokePreset == preset ? Color.accentColor : Color.secondary)
                                        .frame(width: 22, height: 20)
                                        .background(
                                            RoundedRectangle(cornerRadius: 5)
                                                .fill(state.strokePreset == preset ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.06))
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if tool == .symbol {
                        HStack(spacing: 3) {
                            ForEach(AnnotationStampSymbol.allCases) { stamp in
                                Button {
                                    state.selectedStamp = stamp
                                } label: {
                                    Text(stamp.rawValue)
                                        .font(.system(size: 13))
                                        .frame(width: 24, height: 22)
                                        .background(
                                            RoundedRectangle(cornerRadius: 5)
                                                .fill(state.selectedStamp == stamp ? Color.accentColor.opacity(0.22) : Color.clear)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if tool == .mosaic {
                        Picker("", selection: $state.mosaicStyle) {
                            ForEach(MosaicStyle.allCases) { style in
                                Text(style.rawValue).tag(style)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 138)
                    }

                    if tool == .badge {
                        Text("下一个序号：\(state.nextBadgeNumber)")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    VisualEffectBackground(material: .popover, blendingMode: .withinWindow)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.6)
                )
                .shadow(color: Color.black.opacity(0.24), radius: 8, y: 3)
            }
        }
    }

    private func barUtility(_ symbol: String, enabled: Bool, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(enabled ? Color.primary : Color.secondary.opacity(0.35))
                .frame(width: 26, height: 26)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .help(help)
    }
}
