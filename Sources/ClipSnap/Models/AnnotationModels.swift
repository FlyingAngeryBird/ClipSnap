import AppKit
import Foundation
import SwiftUI

public enum AnnotationTool: String, CaseIterable, Identifiable, Sendable {
    case select
    case rectangle
    case ellipse
    case arrow
    case line
    case pen
    case highlighter
    case badge
    case symbol
    case text
    case mosaic
    case crop

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .select: return "选择移动"
        case .rectangle: return "矩形框"
        case .ellipse: return "椭圆框"
        case .arrow: return "箭头"
        case .line: return "直线"
        case .pen: return "画笔"
        case .highlighter: return "荧光高亮"
        case .badge: return "序号标记"
        case .symbol: return "符号印章"
        case .text: return "文字标注"
        case .mosaic: return "马赛克/模糊"
        case .crop: return "裁剪"
        }
    }

    public var shortcutKey: String {
        switch self {
        case .select: return "V"
        case .rectangle: return "R"
        case .ellipse: return "O"
        case .arrow: return "A"
        case .line: return "L"
        case .pen: return "P"
        case .highlighter: return "H"
        case .badge: return "N"
        case .symbol: return "S"
        case .text: return "T"
        case .mosaic: return "M"
        case .crop: return "C"
        }
    }

    public var sfSymbolName: String {
        switch self {
        case .select: return "cursorarrow"
        case .rectangle: return "rectangle"
        case .ellipse: return "oval"
        case .arrow: return "arrow.up.right"
        case .line: return "line.diagonal"
        case .pen: return "pencil.tip"
        case .highlighter: return "highlighter"
        case .badge: return "1.circle.fill"
        case .symbol: return "star.circle"
        case .text: return "character.cursor.ibeam"
        case .mosaic: return "checkerboard.rectangle"
        case .crop: return "crop"
        }
    }

    public var supportsColorPicker: Bool {
        switch self {
        case .mosaic, .crop, .select:
            return false
        default:
            return true
        }
    }

    public var supportsStrokeWidth: Bool {
        switch self {
        case .rectangle, .ellipse, .arrow, .line, .pen, .highlighter, .text:
            return true
        default:
            return false
        }
    }
}

public struct AnnotationColor: Hashable, Codable, Sendable, Identifiable {
    public let id: String
    public let name: String
    public let red: Double
    public let green: Double
    public let blue: Double
    public let alpha: Double

    public init(id: String, name: String, red: Double, green: Double, blue: Double, alpha: Double = 1.0) {
        self.id = id
        self.name = name
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    public var nsColor: NSColor {
        NSColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
    }

    public var swiftUIColor: Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }

    public static let redPreset = AnnotationColor(id: "red", name: "醒目红", red: 1.0, green: 0.23, blue: 0.19)
    public static let orangePreset = AnnotationColor(id: "orange", name: "活力橙", red: 1.0, green: 0.58, blue: 0.0)
    public static let yellowPreset = AnnotationColor(id: "yellow", name: "荧光黄", red: 1.0, green: 0.80, blue: 0.0)
    public static let greenPreset = AnnotationColor(id: "green", name: "清新绿", red: 0.20, green: 0.78, blue: 0.35)
    public static let bluePreset = AnnotationColor(id: "blue", name: "科技蓝", red: 0.0, green: 0.48, blue: 1.0)
    public static let whitePreset = AnnotationColor(id: "white", name: "纯净白", red: 1.0, green: 1.0, blue: 1.0)
    public static let darkPreset = AnnotationColor(id: "dark", name: "极夜黑", red: 0.11, green: 0.11, blue: 0.12)

    public static let presets: [AnnotationColor] = [
        .redPreset, .orangePreset, .yellowPreset, .greenPreset, .bluePreset, .whitePreset, .darkPreset
    ]
}

public enum AnnotationStrokePreset: String, CaseIterable, Identifiable, Sendable {
    case thin = "细"
    case medium = "中"
    case thick = "粗"

    public var id: String { rawValue }

    public var lineWidth: CGFloat {
        switch self {
        case .thin: return 2.5
        case .medium: return 4.5
        case .thick: return 8.0
        }
    }

    public var fontSize: CGFloat {
        switch self {
        case .thin: return 15
        case .medium: return 20
        case .thick: return 28
        }
    }
}

public enum MosaicStyle: String, Codable, Sendable, CaseIterable, Identifiable {
    case pixelate = "马赛克"
    case blur = "高斯模糊"

    public var id: String { rawValue }
}

public enum AnnotationStampSymbol: String, CaseIterable, Identifiable, Sendable {
    case check = "✓"
    case cross = "✗"
    case star = "★"
    case exclamation = "❗"
    case question = "❓"
    case pointer = "➜"
    case fire = "🔥"
    case thumbsUp = "👍"

    public var id: String { rawValue }
}

/// All coordinates live in image point space with top-left origin `(0, 0)` to `imageSize`.
public enum AnnotationShapeKind: Hashable, Codable, Sendable {
    case rectangle(rect: CGRect)
    case ellipse(rect: CGRect)
    case arrow(start: CGPoint, end: CGPoint)
    case line(start: CGPoint, end: CGPoint)
    case pen(points: [CGPoint])
    case highlighter(points: [CGPoint])
    case badge(center: CGPoint, number: Int)
    case symbol(center: CGPoint, glyph: String, fontSize: CGFloat)
    case text(origin: CGPoint, content: String, fontSize: CGFloat, hasBackdrop: Bool)
    case mosaic(rect: CGRect, style: MosaicStyle, intensity: CGFloat)
}

public struct AnnotationElement: Identifiable, Hashable, Codable, Sendable {
    public let id: UUID
    public var shape: AnnotationShapeKind
    public var color: AnnotationColor
    public var lineWidth: CGFloat

    public init(
        id: UUID = UUID(),
        shape: AnnotationShapeKind,
        color: AnnotationColor,
        lineWidth: CGFloat
    ) {
        self.id = id
        self.shape = shape
        self.color = color
        self.lineWidth = lineWidth
    }

    public var boundingBox: CGRect {
        let pad = max(lineWidth * 1.5, 10)
        switch shape {
        case .rectangle(let rect), .ellipse(let rect):
            return rect.standardized.insetBy(dx: -pad, dy: -pad)
        case .mosaic(let rect, _, _):
            return rect.standardized.insetBy(dx: -4, dy: -4)
        case .arrow(let start, let end), .line(let start, let end):
            let minX = min(start.x, end.x)
            let minY = min(start.y, end.y)
            let maxX = max(start.x, end.x)
            let maxY = max(start.y, end.y)
            return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
                .insetBy(dx: -max(pad, 14), dy: -max(pad, 14))
        case .pen(let points), .highlighter(let points):
            guard let first = points.first else { return .zero }
            var minX = first.x, maxX = first.x, minY = first.y, maxY = first.y
            for p in points {
                minX = min(minX, p.x)
                maxX = max(maxX, p.x)
                minY = min(minY, p.y)
                maxY = max(maxY, p.y)
            }
            return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
                .insetBy(dx: -max(pad, 12), dy: -max(pad, 12))
        case .badge(let center, _):
            let r: CGFloat = 17
            return CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
        case .symbol(let center, _, let fontSize):
            let half = fontSize * 0.72
            return CGRect(x: center.x - half, y: center.y - half, width: half * 2, height: half * 2)
        case .text(let origin, let content, let fontSize, _):
            let lines = content.split(separator: "\n", omittingEmptySubsequences: false)
            let longest = lines.map { $0.count }.max() ?? 1
            let width = max(CGFloat(longest) * fontSize * 0.72 + 24, 60)
            let height = max(CGFloat(max(lines.count, 1)) * fontSize * 1.35 + 14, fontSize + 14)
            return CGRect(x: origin.x - 4, y: origin.y - 4, width: width, height: height)
        }
    }

    public func translated(by delta: CGSize) -> AnnotationElement {
        var copy = self
        switch shape {
        case .rectangle(let rect):
            copy.shape = .rectangle(rect: rect.offsetBy(dx: delta.width, dy: delta.height))
        case .ellipse(let rect):
            copy.shape = .ellipse(rect: rect.offsetBy(dx: delta.width, dy: delta.height))
        case .arrow(let s, let e):
            copy.shape = .arrow(
                start: CGPoint(x: s.x + delta.width, y: s.y + delta.height),
                end: CGPoint(x: e.x + delta.width, y: e.y + delta.height)
            )
        case .line(let s, let e):
            copy.shape = .line(
                start: CGPoint(x: s.x + delta.width, y: s.y + delta.height),
                end: CGPoint(x: e.x + delta.width, y: e.y + delta.height)
            )
        case .pen(let pts):
            copy.shape = .pen(points: pts.map { CGPoint(x: $0.x + delta.width, y: $0.y + delta.height) })
        case .highlighter(let pts):
            copy.shape = .highlighter(points: pts.map { CGPoint(x: $0.x + delta.width, y: $0.y + delta.height) })
        case .badge(let center, let number):
            copy.shape = .badge(center: CGPoint(x: center.x + delta.width, y: center.y + delta.height), number: number)
        case .symbol(let center, let glyph, let fontSize):
            copy.shape = .symbol(
                center: CGPoint(x: center.x + delta.width, y: center.y + delta.height),
                glyph: glyph,
                fontSize: fontSize
            )
        case .text(let origin, let content, let fontSize, let hasBackdrop):
            copy.shape = .text(
                origin: CGPoint(x: origin.x + delta.width, y: origin.y + delta.height),
                content: content,
                fontSize: fontSize,
                hasBackdrop: hasBackdrop
            )
        case .mosaic(let rect, let style, let intensity):
            copy.shape = .mosaic(
                rect: rect.offsetBy(dx: delta.width, dy: delta.height),
                style: style,
                intensity: intensity
            )
        }
        return copy
    }
}

public struct AnnotationSnapshot: Equatable, Sendable {
    public let elements: [AnnotationElement]
    public let cropRect: CGRect?
    public let nextBadgeNumber: Int

    public init(elements: [AnnotationElement], cropRect: CGRect?, nextBadgeNumber: Int) {
        self.elements = elements
        self.cropRect = cropRect
        self.nextBadgeNumber = nextBadgeNumber
    }
}

/// Pure stateful annotation model shared by frontend editor canvas and backend high-res renderer.
@MainActor
public final class AnnotationDocument: ObservableObject {
    public let sourceItemID: UUID?
    public let baseImage: NSImage
    public let imageSize: CGSize

    @Published public private(set) var elements: [AnnotationElement] = []
    @Published public private(set) var cropRect: CGRect?
    @Published public var nextBadgeNumber: Int = 1
    @Published public var selectedElementID: UUID?

    private var undoStack: [AnnotationSnapshot] = []
    private var redoStack: [AnnotationSnapshot] = []

    public init(baseImage: NSImage, sourceItemID: UUID? = nil) {
        self.baseImage = baseImage
        self.sourceItemID = sourceItemID
        self.imageSize = baseImage.size
    }

    public var canUndo: Bool { !undoStack.isEmpty }
    public var canRedo: Bool { !redoStack.isEmpty }

    public var activeCanvasSize: CGSize {
        cropRect?.size ?? imageSize
    }

    private func recordSnapshotForUndo() {
        undoStack.append(
            AnnotationSnapshot(
                elements: elements,
                cropRect: cropRect,
                nextBadgeNumber: nextBadgeNumber
            )
        )
        redoStack.removeAll()
    }

    public func addElement(_ element: AnnotationElement) {
        recordSnapshotForUndo()
        elements.append(element)
        if case .badge(_, let num) = element.shape {
            nextBadgeNumber = max(nextBadgeNumber, num + 1)
        }
        selectedElementID = element.id
    }

    public func updateElement(_ updated: AnnotationElement, recordUndo: Bool = true) {
        guard let idx = elements.firstIndex(where: { $0.id == updated.id }) else { return }
        if recordUndo {
            recordSnapshotForUndo()
        }
        elements[idx] = updated
    }

    public func beginInteractiveMove() {
        recordSnapshotForUndo()
    }

    public func translateSelected(by delta: CGSize) {
        guard let id = selectedElementID,
              let idx = elements.firstIndex(where: { $0.id == id }) else { return }
        elements[idx] = elements[idx].translated(by: delta)
    }

    public func deleteSelected() {
        guard let id = selectedElementID,
              let idx = elements.firstIndex(where: { $0.id == id }) else { return }
        recordSnapshotForUndo()
        elements.remove(at: idx)
        selectedElementID = nil
    }

    public func applyCrop(_ rect: CGRect) {
        let clamped = rect.standardized.intersection(CGRect(origin: .zero, size: imageSize))
        guard clamped.width >= 16, clamped.height >= 16 else { return }
        recordSnapshotForUndo()
        cropRect = clamped
        selectedElementID = nil
    }

    public func resetCrop() {
        guard cropRect != nil else { return }
        recordSnapshotForUndo()
        cropRect = nil
    }

    public func clearAll() {
        guard !elements.isEmpty || cropRect != nil else { return }
        recordSnapshotForUndo()
        elements.removeAll()
        cropRect = nil
        nextBadgeNumber = 1
        selectedElementID = nil
    }

    public func undo() {
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(
            AnnotationSnapshot(
                elements: elements,
                cropRect: cropRect,
                nextBadgeNumber: nextBadgeNumber
            )
        )
        elements = previous.elements
        cropRect = previous.cropRect
        nextBadgeNumber = previous.nextBadgeNumber
        if let selected = selectedElementID, !elements.contains(where: { $0.id == selected }) {
            selectedElementID = nil
        }
    }

    public func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(
            AnnotationSnapshot(
                elements: elements,
                cropRect: cropRect,
                nextBadgeNumber: nextBadgeNumber
            )
        )
        elements = next.elements
        cropRect = next.cropRect
        nextBadgeNumber = next.nextBadgeNumber
    }

    public func hitTestElement(at imagePoint: CGPoint) -> AnnotationElement? {
        for element in elements.reversed() {
            if element.boundingBox.contains(imagePoint) {
                return element
            }
        }
        return nil
    }
}
