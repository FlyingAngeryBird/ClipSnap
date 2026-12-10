import AppKit
import SwiftUI

public struct AnnotationCanvasRepresentable: NSViewRepresentable {
    @ObservedObject public var viewModel: AnnotationEditorViewModel

    public init(viewModel: AnnotationEditorViewModel) {
        self.viewModel = viewModel
    }

    public func makeNSView(context: Context) -> AnnotationCanvasNSView {
        let view = AnnotationCanvasNSView(viewModel: viewModel)
        return view
    }

    public func updateNSView(_ nsView: AnnotationCanvasNSView, context: Context) {
        nsView.syncFromViewModel()
    }
}

/// Pure AppKit flipped canvas delivering responsive Retina vector drawing, hit-testing,
/// inline text editing, mosaic preview, and crop overlay.
@MainActor
public final class AnnotationCanvasNSView: NSView, NSTextFieldDelegate {
    public override var isFlipped: Bool { true }
    public override var acceptsFirstResponder: Bool { true }

    private let viewModel: AnnotationEditorViewModel
    private let baseCGImage: CGImage?

    private var dragStartPoint: CGPoint?
    private var lastMovePoint: CGPoint?
    private var draftElement: AnnotationElement?
    private var isDraggingSelection = false
    private var inlineTextField: NSTextField?
    private var inlineTextOrigin: CGPoint?

    public init(viewModel: AnnotationEditorViewModel) {
        self.viewModel = viewModel
        self.baseCGImage = viewModel.document.baseImage.cgImage(forProposedRect: nil, context: nil, hints: nil)
        super.init(frame: CGRect(origin: .zero, size: viewModel.document.activeCanvasSize))
        wantsLayer = true
        viewModel.onCommitPendingEdits = { [weak self] in
            self?.commitInlineText()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func syncFromViewModel() {
        let zoom = viewModel.zoomScale
        let size = viewModel.document.activeCanvasSize
        let scaledSize = CGSize(width: max(1, size.width * zoom), height: max(1, size.height * zoom))
        if frame.size != scaledSize {
            frame.size = scaledSize
        }
        needsDisplay = true
    }

    // MARK: - Coordinate Conversion

    private var cropOrigin: CGPoint {
        viewModel.document.cropRect?.origin ?? .zero
    }

    private func imagePoint(from event: NSEvent) -> CGPoint {
        let local = convert(event.locationInWindow, from: nil)
        let zoom = max(0.1, viewModel.zoomScale)
        return CGPoint(
            x: local.x / zoom + cropOrigin.x,
            y: local.y / zoom + cropOrigin.y
        )
    }

    private func viewPoint(from imagePoint: CGPoint) -> CGPoint {
        let zoom = viewModel.zoomScale
        return CGPoint(
            x: (imagePoint.x - cropOrigin.x) * zoom,
            y: (imagePoint.y - cropOrigin.y) * zoom
        )
    }

    // MARK: - Drawing

    public override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }

        let zoom = viewModel.zoomScale
        let baseSize = viewModel.document.imageSize

        ctx.saveGState()
        ctx.scaleBy(x: zoom, y: zoom)
        ctx.translateBy(x: -cropOrigin.x, y: -cropOrigin.y)

        // Draw base image
        ctx.saveGState()
        if let baseCGImage {
            ctx.translateBy(x: 0, y: baseSize.height)
            ctx.scaleBy(x: 1, y: -1)
            ctx.draw(baseCGImage, in: CGRect(origin: .zero, size: baseSize))
        } else {
            viewModel.document.baseImage.draw(
                in: CGRect(origin: .zero, size: baseSize),
                from: .zero,
                operation: .sourceOver,
                fraction: 1.0,
                respectFlipped: true,
                hints: nil
            )
        }
        ctx.restoreGState()

        // Draw committed elements
        let selectedID = viewModel.document.selectedElementID
        for element in viewModel.document.elements {
            AnnotationRenderer.draw(
                element: element,
                baseCGImage: baseCGImage,
                baseImageSize: baseSize,
                in: ctx,
                isSelected: element.id == selectedID
            )
        }

        // Draw active drag preview
        if let draft = draftElement {
            AnnotationRenderer.draw(
                element: draft,
                baseCGImage: baseCGImage,
                baseImageSize: baseSize,
                in: ctx,
                isSelected: false
            )
        }

        // Draw pending crop mask & rule-of-thirds grid
        if viewModel.activeTool == .crop, let cropRect = viewModel.pendingCropRect?.standardized {
            drawCropOverlay(cropRect: cropRect, canvasBounds: CGRect(origin: cropOrigin, size: viewModel.document.activeCanvasSize), in: ctx)
        }

        ctx.restoreGState()
    }

    private func drawCropOverlay(cropRect: CGRect, canvasBounds: CGRect, in ctx: CGContext) {
        ctx.saveGState()
        // Dim everything outside cropRect using even-odd fill
        let maskPath = CGMutablePath()
        maskPath.addRect(canvasBounds)
        maskPath.addRect(cropRect)
        ctx.addPath(maskPath)
        ctx.setFillColor(NSColor.black.withAlphaComponent(0.52).cgColor)
        ctx.fillPath(using: .evenOdd)

        // Crisp white crop border
        ctx.setStrokeColor(NSColor.white.cgColor)
        ctx.setLineWidth(1.5 / max(0.3, viewModel.zoomScale))
        ctx.stroke(cropRect)

        // Subtle rule-of-thirds lines
        ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.45).cgColor)
        ctx.setLineWidth(0.75 / max(0.3, viewModel.zoomScale))
        for i in 1...2 {
            let x = cropRect.minX + cropRect.width * CGFloat(i) / 3
            let y = cropRect.minY + cropRect.height * CGFloat(i) / 3
            ctx.move(to: CGPoint(x: x, y: cropRect.minY))
            ctx.addLine(to: CGPoint(x: x, y: cropRect.maxY))
            ctx.move(to: CGPoint(x: cropRect.minX, y: y))
            ctx.addLine(to: CGPoint(x: cropRect.maxX, y: y))
        }
        ctx.strokePath()
        ctx.restoreGState()
    }

    // MARK: - Mouse Interaction

    public override func mouseDown(with event: NSEvent) {
        if inlineTextField != nil {
            commitInlineText()
        }

        let pt = imagePoint(from: event)
        dragStartPoint = pt
        lastMovePoint = pt
        isDraggingSelection = false

        switch viewModel.activeTool {
        case .select:
            if let hit = viewModel.document.hitTestElement(at: pt) {
                viewModel.document.selectedElementID = hit.id
                viewModel.document.beginInteractiveMove()
                isDraggingSelection = true
            } else {
                viewModel.document.selectedElementID = nil
            }
            needsDisplay = true

        case .badge:
            let elem = AnnotationElement(
                shape: .badge(center: pt, number: viewModel.document.nextBadgeNumber),
                color: viewModel.selectedColor,
                lineWidth: viewModel.strokePreset.lineWidth
            )
            viewModel.document.addElement(elem)
            needsDisplay = true

        case .symbol:
            let elem = AnnotationElement(
                shape: .symbol(
                    center: pt,
                    glyph: viewModel.selectedStamp.rawValue,
                    fontSize: max(26, viewModel.strokePreset.fontSize * 1.45)
                ),
                color: viewModel.selectedColor,
                lineWidth: viewModel.strokePreset.lineWidth
            )
            viewModel.document.addElement(elem)
            needsDisplay = true

        case .text:
            beginInlineTextInput(at: pt)

        case .pen:
            draftElement = AnnotationElement(
                shape: .pen(points: [pt]),
                color: viewModel.selectedColor,
                lineWidth: viewModel.strokePreset.lineWidth
            )
            needsDisplay = true

        case .highlighter:
            draftElement = AnnotationElement(
                shape: .highlighter(points: [pt]),
                color: viewModel.selectedColor,
                lineWidth: viewModel.strokePreset.lineWidth
            )
            needsDisplay = true

        case .rectangle, .ellipse, .arrow, .line, .mosaic:
            draftElement = buildDragElement(from: pt, to: pt)
            needsDisplay = true

        case .crop:
            viewModel.pendingCropRect = CGRect(origin: pt, size: .zero)
            needsDisplay = true
        }
    }

    public override func mouseDragged(with event: NSEvent) {
        guard let start = dragStartPoint else { return }
        let current = imagePoint(from: event)

        switch viewModel.activeTool {
        case .select:
            if isDraggingSelection, let last = lastMovePoint {
                let delta = CGSize(width: current.x - last.x, height: current.y - last.y)
                viewModel.document.translateSelected(by: delta)
                lastMovePoint = current
                needsDisplay = true
            }

        case .pen:
            if var draft = draftElement, case .pen(var pts) = draft.shape {
                if let last = pts.last, hypot(current.x - last.x, current.y - last.y) >= 1.5 {
                    pts.append(current)
                    draft.shape = .pen(points: pts)
                    draftElement = draft
                    needsDisplay = true
                }
            }

        case .highlighter:
            if var draft = draftElement, case .highlighter(var pts) = draft.shape {
                if let last = pts.last, hypot(current.x - last.x, current.y - last.y) >= 1.5 {
                    pts.append(current)
                    draft.shape = .highlighter(points: pts)
                    draftElement = draft
                    needsDisplay = true
                }
            }

        case .rectangle, .ellipse, .arrow, .line, .mosaic:
            draftElement = buildDragElement(from: start, to: current)
            needsDisplay = true

        case .crop:
            let rect = CGRect(
                x: min(start.x, current.x),
                y: min(start.y, current.y),
                width: abs(current.x - start.x),
                height: abs(current.y - start.y)
            ).intersection(CGRect(origin: cropOrigin, size: viewModel.document.activeCanvasSize))
            viewModel.pendingCropRect = rect
            needsDisplay = true

        case .badge, .symbol, .text:
            break
        }
    }

    public override func mouseUp(with event: NSEvent) {
        defer {
            dragStartPoint = nil
            lastMovePoint = nil
            isDraggingSelection = false
        }

        if let draft = draftElement {
            draftElement = nil
            if isSignificant(element: draft) {
                viewModel.document.addElement(draft)
            }
            needsDisplay = true
        }
    }

    private func buildDragElement(from start: CGPoint, to end: CGPoint) -> AnnotationElement {
        let rect = CGRect(
            x: min(start.x, end.x),
            y: min(start.y, end.y),
            width: abs(end.x - start.x),
            height: abs(end.y - start.y)
        )
        let shape: AnnotationShapeKind
        switch viewModel.activeTool {
        case .rectangle:
            shape = .rectangle(rect: rect)
        case .ellipse:
            shape = .ellipse(rect: rect)
        case .arrow:
            shape = .arrow(start: start, end: end)
        case .line:
            shape = .line(start: start, end: end)
        case .mosaic:
            shape = .mosaic(rect: rect, style: viewModel.mosaicStyle, intensity: viewModel.mosaicIntensity)
        default:
            shape = .rectangle(rect: rect)
        }
        return AnnotationElement(
            shape: shape,
            color: viewModel.selectedColor,
            lineWidth: viewModel.strokePreset.lineWidth
        )
    }

    private func isSignificant(element: AnnotationElement) -> Bool {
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

    // MARK: - Inline Text Editor

    private func beginInlineTextInput(at imagePt: CGPoint) {
        commitInlineText()

        let vp = viewPoint(from: imagePt)
        let fontSize = viewModel.strokePreset.fontSize * viewModel.zoomScale
        let field = NSTextField(frame: CGRect(x: vp.x - 4, y: vp.y - 4, width: 220, height: max(30, fontSize + 14)))
        field.font = NSFont.systemFont(ofSize: fontSize, weight: .semibold)
        field.textColor = viewModel.selectedColor.nsColor
        field.backgroundColor = NSColor.black.withAlphaComponent(0.65)
        field.drawsBackground = true
        field.isBordered = true
        field.focusRingType = .none
        field.placeholderString = "输入文字，回车确认…"
        field.delegate = self

        addSubview(field)
        window?.makeFirstResponder(field)

        inlineTextField = field
        inlineTextOrigin = imagePt
        viewModel.isEditingInlineText = true
    }

    public func commitInlineText() {
        guard let field = inlineTextField, let origin = inlineTextOrigin else { return }
        let text = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        field.removeFromSuperview()
        inlineTextField = nil
        inlineTextOrigin = nil
        viewModel.isEditingInlineText = false

        if !text.isEmpty {
            let elem = AnnotationElement(
                shape: .text(
                    origin: origin,
                    content: text,
                    fontSize: viewModel.strokePreset.fontSize,
                    hasBackdrop: viewModel.textHasBackdrop
                ),
                color: viewModel.selectedColor,
                lineWidth: viewModel.strokePreset.lineWidth
            )
            viewModel.document.addElement(elem)
            needsDisplay = true
        }
    }

    public func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        if commandSelector == #selector(NSResponder.insertNewline(_:)) {
            commitInlineText()
            return true
        }
        if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
            inlineTextField?.removeFromSuperview()
            inlineTextField = nil
            inlineTextOrigin = nil
            viewModel.isEditingInlineText = false
            return true
        }
        return false
    }
}
