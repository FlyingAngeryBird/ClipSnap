import AppKit
import Combine
import Foundation

@MainActor
public final class AnnotationEditorViewModel: ObservableObject {
    public let document: AnnotationDocument

    @Published public var activeTool: AnnotationTool = .arrow
    @Published public var selectedColor: AnnotationColor = .redPreset
    @Published public var strokePreset: AnnotationStrokePreset = .medium
    @Published public var selectedStamp: AnnotationStampSymbol = .check
    @Published public var mosaicStyle: MosaicStyle = .pixelate
    @Published public var mosaicIntensity: CGFloat = 14
    @Published public var textHasBackdrop: Bool = true
    @Published public var zoomScale: CGFloat = 1.0
    @Published public var pendingCropRect: CGRect?
    @Published public var isEditingInlineText: Bool = false

    private let clipboardService: ClipboardServiceProtocol
    private let renderService: ImageRenderServiceProtocol
    private var cancellables = Set<AnyCancellable>()

    public var onRequestClose: (() -> Void)?
    public var onCommitPendingEdits: (() -> Void)?

    public init(
        document: AnnotationDocument,
        clipboardService: ClipboardServiceProtocol,
        renderService: ImageRenderServiceProtocol,
        defaultMosaicStyle: MosaicStyle = .pixelate
    ) {
        self.document = document
        self.clipboardService = clipboardService
        self.renderService = renderService
        self.mosaicStyle = defaultMosaicStyle

        // Forward document mutations to SwiftUI view updates
        document.objectWillChange
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)
    }

    public func selectTool(_ tool: AnnotationTool) {
        if activeTool == .crop && tool != .crop {
            pendingCropRect = nil
        }
        activeTool = tool
        if tool != .select {
            document.selectedElementID = nil
        }
    }

    public func selectColor(_ color: AnnotationColor) {
        selectedColor = color
        // Live-recolor selected element if user is in select mode
        if activeTool == .select,
           let id = document.selectedElementID,
           var element = document.elements.first(where: { $0.id == id }) {
            element.color = color
            document.updateElement(element, recordUndo: true)
        }
    }

    public func selectStroke(_ preset: AnnotationStrokePreset) {
        strokePreset = preset
        if activeTool == .select,
           let id = document.selectedElementID,
           var element = document.elements.first(where: { $0.id == id }) {
            element.lineWidth = preset.lineWidth
            document.updateElement(element, recordUndo: true)
        }
    }

    public func resetBadgeCounter() {
        document.nextBadgeNumber = 1
    }

    public func applyPendingCrop() {
        guard let rect = pendingCropRect else { return }
        document.applyCrop(rect)
        pendingCropRect = nil
        activeTool = .arrow
    }

    public func cancelPendingCrop() {
        pendingCropRect = nil
        activeTool = .select
    }

    public func zoomIn() {
        zoomScale = min(3.0, (zoomScale * 1.25 * 100).rounded() / 100)
    }

    public func zoomOut() {
        zoomScale = max(0.3, (zoomScale / 1.25 * 100).rounded() / 100)
    }

    public func resetZoom() {
        zoomScale = 1.0
    }

    public func commit(autoPaste: Bool) {
        onCommitPendingEdits?()
        let finalImage = renderService.renderFinalImage(from: document)
        onRequestClose?()
        Task { @MainActor in
            let result = await clipboardService.saveEditedImage(
                finalImage,
                sourceItemID: document.sourceItemID,
                autoPaste: autoPaste
            )
            let symbol: String
            switch result.outcome {
            case .pasted: symbol = "checkmark.circle.fill"
            case .copiedOnly: symbol = "doc.on.clipboard.fill"
            case .failed: symbol = "exclamationmark.triangle.fill"
            }
            HUDToastPresenter.shared.show(result.outcome.toastMessage, symbolName: symbol)
        }
    }

    public func savePNGToDisk() {
        onCommitPendingEdits?()
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        panel.nameFieldStringValue = "ClipSnap-\(formatter.string(from: Date())).png"
        panel.canCreateDirectories = true

        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try renderService.saveToFile(document: document, url: url)
            HUDToastPresenter.shared.show("已保存至 \(url.lastPathComponent)", symbolName: "square.and.arrow.down.fill")
        } catch {
            HUDToastPresenter.shared.show("保存失败：\(error.localizedDescription)", symbolName: "exclamationmark.triangle.fill")
        }
    }
}
