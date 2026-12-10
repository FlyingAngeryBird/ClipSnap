import AppKit
import CoreImage
import Foundation

/// Pure AppKit / CoreGraphics / CoreImage renderer used both for live canvas display
/// and full-resolution Retina PNG export.
public final class AnnotationRenderer {
    private static let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    public init() {}

    /// Draws a single annotation element in flipped (top-left origin) image-point coordinates.
    public static func draw(
        element: AnnotationElement,
        baseCGImage: CGImage?,
        baseImageSize: CGSize,
        in ctx: CGContext,
        isSelected: Bool = false
    ) {
        ctx.saveGState()

        switch element.shape {
        case .rectangle(let rawRect):
            let rect = rawRect.standardized
            configureShadow(in: ctx)
            ctx.setStrokeColor(element.color.nsColor.cgColor)
            ctx.setLineWidth(element.lineWidth)
            ctx.setLineJoin(.round)
            let path = CGPath(roundedRect: rect, cornerWidth: 3, cornerHeight: 3, transform: nil)
            ctx.addPath(path)
            ctx.strokePath()

        case .ellipse(let rawRect):
            let rect = rawRect.standardized
            configureShadow(in: ctx)
            ctx.setStrokeColor(element.color.nsColor.cgColor)
            ctx.setLineWidth(element.lineWidth)
            ctx.strokeEllipse(in: rect)

        case .line(let start, let end):
            configureShadow(in: ctx)
            ctx.setStrokeColor(element.color.nsColor.cgColor)
            ctx.setLineWidth(element.lineWidth)
            ctx.setLineCap(.round)
            ctx.move(to: start)
            ctx.addLine(to: end)
            ctx.strokePath()

        case .arrow(let start, let end):
            drawArrow(from: start, to: end, color: element.color.nsColor, lineWidth: element.lineWidth, in: ctx)

        case .pen(let points):
            drawSmoothStroke(
                points: points,
                color: element.color.nsColor,
                lineWidth: element.lineWidth,
                alpha: 1.0,
                withShadow: true,
                in: ctx
            )

        case .highlighter(let points):
            drawSmoothStroke(
                points: points,
                color: element.color.nsColor,
                lineWidth: max(element.lineWidth * 3.6, 14),
                alpha: 0.36,
                withShadow: false,
                in: ctx
            )

        case .badge(let center, let number):
            drawBadge(center: center, number: number, color: element.color.nsColor, in: ctx)

        case .symbol(let center, let glyph, let fontSize):
            drawSymbol(center: center, glyph: glyph, fontSize: fontSize, color: element.color.nsColor, in: ctx)

        case .text(let origin, let content, let fontSize, let hasBackdrop):
            drawText(
                origin: origin,
                content: content,
                fontSize: fontSize,
                color: element.color.nsColor,
                hasBackdrop: hasBackdrop,
                in: ctx
            )

        case .mosaic(let rawRect, let style, let intensity):
            drawMosaic(
                rect: rawRect.standardized,
                style: style,
                intensity: intensity,
                baseCGImage: baseCGImage,
                baseImageSize: baseImageSize,
                in: ctx
            )
        }

        ctx.restoreGState()

        if isSelected {
            drawSelectionFrame(for: element.boundingBox, in: ctx)
        }
    }

    /// Composites the base image, optional crop rect, and all vector/mosaic elements into a sharp NSImage.
    @MainActor
    public static func renderFinalImage(from document: AnnotationDocument) -> NSImage {
        let baseSize = document.imageSize
        let crop = document.cropRect?.standardized.intersection(CGRect(origin: .zero, size: baseSize))
        let outputSize = crop?.size ?? baseSize
        guard outputSize.width >= 1, outputSize.height >= 1 else {
            return document.baseImage
        }

        let baseCG = document.baseImage.cgImage(forProposedRect: nil, context: nil, hints: nil)
        let pixelScale: CGFloat
        if let cg = baseCG, baseSize.width > 0 {
            pixelScale = max(1.0, CGFloat(cg.width) / baseSize.width)
        } else {
            pixelScale = NSScreen.main?.backingScaleFactor ?? 2.0
        }

        let pixelWidth = max(1, Int(round(outputSize.width * pixelScale)))
        let pixelHeight = max(1, Int(round(outputSize.height * pixelScale)))

        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pixelWidth,
            pixelsHigh: pixelHeight,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            return document.baseImage
        }
        rep.size = outputSize

        guard let nsContext = NSGraphicsContext(bitmapImageRep: rep) else {
            return document.baseImage
        }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = nsContext
        let ctx = nsContext.cgContext

        // Flip to top-left coordinate space matching AnnotationElement coordinates
        ctx.translateBy(x: 0, y: outputSize.height)
        ctx.scaleBy(x: 1, y: -1)

        if let crop {
            ctx.translateBy(x: -crop.origin.x, y: -crop.origin.y)
        }

        // Draw base image right-side up in flipped context
        ctx.saveGState()
        if let baseCG {
            ctx.translateBy(x: 0, y: baseSize.height)
            ctx.scaleBy(x: 1, y: -1)
            ctx.draw(baseCG, in: CGRect(origin: .zero, size: baseSize))
        } else {
            document.baseImage.draw(
                in: CGRect(origin: .zero, size: baseSize),
                from: .zero,
                operation: .sourceOver,
                fraction: 1.0,
                respectFlipped: true,
                hints: nil
            )
        }
        ctx.restoreGState()

        // Draw all annotations in z-order
        for element in document.elements {
            draw(element: element, baseCGImage: baseCG, baseImageSize: baseSize, in: ctx, isSelected: false)
        }

        NSGraphicsContext.restoreGraphicsState()

        let result = NSImage(size: outputSize)
        result.addRepresentation(rep)
        return result
    }

    @MainActor
    public static func pngData(from document: AnnotationDocument) -> Data? {
        let finalImage = renderFinalImage(from: document)
        if let bitmap = finalImage.representations.compactMap({ $0 as? NSBitmapImageRep }).first {
            return bitmap.representation(using: .png, properties: [:])
        }
        guard let tiff = finalImage.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff) else { return nil }
        return rep.representation(using: .png, properties: [:])
    }

    // MARK: - Drawing Primitives

    private static func configureShadow(in ctx: CGContext) {
        ctx.setShadow(
            offset: CGSize(width: 0, height: 1.5),
            blur: 3.5,
            color: NSColor.black.withAlphaComponent(0.28).cgColor
        )
    }

    private static func drawArrow(from start: CGPoint, to end: CGPoint, color: NSColor, lineWidth: CGFloat, in ctx: CGContext) {
        let dx = end.x - start.x
        let dy = end.y - start.y
        let length = hypot(dx, dy)
        guard length > 2 else { return }

        let angle = atan2(dy, dx)
        let headLength = min(length * 0.48, max(14, lineWidth * 3.8))
        let headWidth = headLength * 0.78

        let shaftEnd = CGPoint(
            x: end.x - cos(angle) * (headLength * 0.72),
            y: end.y - sin(angle) * (headLength * 0.72)
        )

        configureShadow(in: ctx)
        ctx.setStrokeColor(color.cgColor)
        ctx.setFillColor(color.cgColor)
        ctx.setLineWidth(lineWidth)
        ctx.setLineCap(.round)

        ctx.move(to: start)
        ctx.addLine(to: shaftEnd)
        ctx.strokePath()

        let leftWing = CGPoint(
            x: end.x - cos(angle) * headLength + sin(angle) * (headWidth / 2),
            y: end.y - sin(angle) * headLength - cos(angle) * (headWidth / 2)
        )
        let rightWing = CGPoint(
            x: end.x - cos(angle) * headLength - sin(angle) * (headWidth / 2),
            y: end.y - sin(angle) * headLength + cos(angle) * (headWidth / 2)
        )
        let notch = CGPoint(
            x: end.x - cos(angle) * (headLength * 0.78),
            y: end.y - sin(angle) * (headLength * 0.78)
        )

        ctx.beginPath()
        ctx.move(to: end)
        ctx.addLine(to: leftWing)
        ctx.addLine(to: notch)
        ctx.addLine(to: rightWing)
        ctx.closePath()
        ctx.fillPath()
    }

    private static func drawSmoothStroke(
        points: [CGPoint],
        color: NSColor,
        lineWidth: CGFloat,
        alpha: CGFloat,
        withShadow: Bool,
        in ctx: CGContext
    ) {
        guard !points.isEmpty else { return }
        if withShadow {
            configureShadow(in: ctx)
        }
        ctx.setStrokeColor(color.withAlphaComponent(alpha).cgColor)
        ctx.setLineWidth(lineWidth)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        if points.count == 1 {
            ctx.move(to: points[0])
            ctx.addLine(to: CGPoint(x: points[0].x + 0.5, y: points[0].y + 0.5))
            ctx.strokePath()
            return
        }

        ctx.beginPath()
        ctx.move(to: points[0])
        if points.count == 2 {
            ctx.addLine(to: points[1])
        } else {
            for i in 1..<(points.count - 1) {
                let mid = CGPoint(
                    x: (points[i].x + points[i + 1].x) / 2,
                    y: (points[i].y + points[i + 1].y) / 2
                )
                ctx.addQuadCurve(to: mid, control: points[i])
            }
            if let last = points.last {
                ctx.addLine(to: last)
            }
        }
        ctx.strokePath()
    }

    private static func drawBadge(center: CGPoint, number: Int, color: NSColor, in ctx: CGContext) {
        let radius: CGFloat = 14.5
        let circleRect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)

        configureShadow(in: ctx)
        ctx.setFillColor(color.cgColor)
        ctx.fillEllipse(in: circleRect)

        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        ctx.setStrokeColor(NSColor.white.cgColor)
        ctx.setLineWidth(2.2)
        ctx.strokeEllipse(in: circleRect)

        let text = "\(number)" as NSString
        let font = NSFont.systemFont(ofSize: number >= 10 ? 13.5 : 15, weight: .bold)
        let textColor: NSColor = (color == AnnotationColor.whitePreset.nsColor || color == AnnotationColor.yellowPreset.nsColor)
            ? .black
            : .white
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: textColor
        ]
        let size = text.size(withAttributes: attrs)
        let drawOrigin = CGPoint(x: center.x - size.width / 2, y: center.y - size.height / 2)
        text.draw(at: drawOrigin, withAttributes: attrs)
    }

    private static func drawSymbol(center: CGPoint, glyph: String, fontSize: CGFloat, color: NSColor, in ctx: CGContext) {
        configureShadow(in: ctx)
        let str = glyph as NSString
        let font = NSFont.systemFont(ofSize: fontSize, weight: .bold)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color
        ]
        let size = str.size(withAttributes: attrs)
        let origin = CGPoint(x: center.x - size.width / 2, y: center.y - size.height / 2)
        str.draw(at: origin, withAttributes: attrs)
    }

    private static func drawText(
        origin: CGPoint,
        content: String,
        fontSize: CGFloat,
        color: NSColor,
        hasBackdrop: Bool,
        in ctx: CGContext
    ) {
        guard !content.isEmpty else { return }
        let str = content as NSString
        let font = NSFont.systemFont(ofSize: fontSize, weight: .semibold)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color
        ]
        let size = str.size(withAttributes: attrs)

        if hasBackdrop {
            let padX: CGFloat = 9
            let padY: CGFloat = 4
            let bgRect = CGRect(
                x: origin.x - padX,
                y: origin.y - padY,
                width: size.width + padX * 2,
                height: size.height + padY * 2
            )
            let isDarkText = (color.redComponent + color.greenComponent + color.blueComponent) < 1.0
            let bgColor = isDarkText
                ? NSColor.white.withAlphaComponent(0.88)
                : NSColor.black.withAlphaComponent(0.72)

            configureShadow(in: ctx)
            ctx.setFillColor(bgColor.cgColor)
            let path = CGPath(roundedRect: bgRect, cornerWidth: 6, cornerHeight: 6, transform: nil)
            ctx.addPath(path)
            ctx.fillPath()
            ctx.setShadow(offset: .zero, blur: 0, color: nil)
        } else {
            configureShadow(in: ctx)
        }

        str.draw(at: origin, withAttributes: attrs)
    }

    private static func drawMosaic(
        rect: CGRect,
        style: MosaicStyle,
        intensity: CGFloat,
        baseCGImage: CGImage?,
        baseImageSize: CGSize,
        in ctx: CGContext
    ) {
        guard rect.width >= 2, rect.height >= 2 else { return }

        if let baseCGImage, baseImageSize.width > 0, baseImageSize.height > 0 {
            let scaleX = CGFloat(baseCGImage.width) / baseImageSize.width
            let scaleY = CGFloat(baseCGImage.height) / baseImageSize.height

            let clamped = rect.intersection(CGRect(origin: .zero, size: baseImageSize))
            if clamped.width >= 2, clamped.height >= 2 {
                // CGImage cropping uses top-left pixel coordinates
                let pixelCrop = CGRect(
                    x: floor(clamped.origin.x * scaleX),
                    y: floor(clamped.origin.y * scaleY),
                    width: ceil(clamped.width * scaleX),
                    height: ceil(clamped.height * scaleY)
                )

                if let croppedCG = baseCGImage.cropping(to: pixelCrop) {
                    let ciInput = CIImage(cgImage: croppedCG)
                    let filtered: CIImage?
                    switch style {
                    case .pixelate:
                        let filter = CIFilter(name: "CIPixellate")
                        filter?.setValue(ciInput, forKey: kCIInputImageKey)
                        filter?.setValue(max(6, intensity * scaleX), forKey: kCIInputScaleKey)
                        filtered = filter?.outputImage?.cropped(to: ciInput.extent)
                    case .blur:
                        let filter = CIFilter(name: "CIGaussianBlur")
                        filter?.setValue(ciInput.clampedToExtent(), forKey: kCIInputImageKey)
                        filter?.setValue(max(4, intensity * 0.7 * scaleX), forKey: kCIInputRadiusKey)
                        filtered = filter?.outputImage?.cropped(to: ciInput.extent)
                    }

                    if let output = filtered,
                       let renderedCG = ciContext.createCGImage(output, from: ciInput.extent) {
                        ctx.saveGState()
                        let clipPath = CGPath(roundedRect: clamped, cornerWidth: 3, cornerHeight: 3, transform: nil)
                        ctx.addPath(clipPath)
                        ctx.clip()
                        // Flip locally so CGImage renders right-side up in our flipped context
                        ctx.translateBy(x: clamped.origin.x, y: clamped.maxY)
                        ctx.scaleBy(x: 1, y: -1)
                        ctx.draw(renderedCG, in: CGRect(origin: .zero, size: clamped.size))
                        ctx.restoreGState()
                        return
                    }
                }
            }
        }

        // Lightweight fallback mosaic pattern if CGImage unavailable
        ctx.saveGState()
        let block = max(6, intensity)
        ctx.clip(to: rect)
        let cols = Int(ceil(rect.width / block))
        let rows = Int(ceil(rect.height / block))
        for r in 0..<rows {
            for c in 0..<cols {
                let shade: CGFloat = ((r + c) % 3 == 0) ? 0.35 : (((r + c) % 3 == 1) ? 0.55 : 0.72)
                ctx.setFillColor(NSColor(white: shade, alpha: 0.92).cgColor)
                ctx.fill(CGRect(
                    x: rect.minX + CGFloat(c) * block,
                    y: rect.minY + CGFloat(r) * block,
                    width: block,
                    height: block
                ))
            }
        }
        ctx.restoreGState()
    }

    private static func drawSelectionFrame(for rect: CGRect, in ctx: CGContext) {
        ctx.saveGState()
        ctx.setStrokeColor(NSColor.controlAccentColor.cgColor)
        ctx.setLineWidth(1.4)
        ctx.setLineDash(phase: 0, lengths: [5, 3])
        ctx.stroke(rect)

        ctx.setLineDash(phase: 0, lengths: [])
        let handleSize: CGFloat = 7
        let corners = [
            CGPoint(x: rect.minX, y: rect.minY),
            CGPoint(x: rect.maxX, y: rect.minY),
            CGPoint(x: rect.minX, y: rect.maxY),
            CGPoint(x: rect.maxX, y: rect.maxY)
        ]
        for pt in corners {
            let hRect = CGRect(x: pt.x - handleSize / 2, y: pt.y - handleSize / 2, width: handleSize, height: handleSize)
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fillEllipse(in: hRect)
            ctx.setStrokeColor(NSColor.controlAccentColor.cgColor)
            ctx.setLineWidth(1.5)
            ctx.strokeEllipse(in: hRect)
        }
        ctx.restoreGState()
    }
}
