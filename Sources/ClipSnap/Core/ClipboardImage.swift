import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

struct ClipboardImage: Sendable {
    let png: Data
    let thumbnail: Data
    let width: Int
    let height: Int
    let contentHash: String

    init?(data: Data) {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let orientation = properties?[kCGImagePropertyOrientation] as? Int ?? 1
        let image: CGImage?
        if orientation != 1,
           let width = properties?[kCGImagePropertyPixelWidth] as? Int,
           let height = properties?[kCGImagePropertyPixelHeight] as? Int {
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: max(width, height)
            ]
            image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        } else {
            image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        }
        guard let image else { return nil }
        self.init(image: image)
    }

    init?(image: CGImage) {
        guard let png = Self.encode(image, as: .png),
              let preview = Self.makeThumbnail(image),
              let thumbnail = Self.encode(preview, as: .jpeg, options: [kCGImageDestinationLossyCompressionQuality: 0.78])
        else { return nil }
        self.png = png
        self.thumbnail = thumbnail
        width = image.width
        height = image.height
        contentHash = ClipboardEntry.digest(png, kind: .image)
    }

    func historyItem(sourceName: String?, sourceBundleID: String?, date: Date = Date()) -> ClipboardItem {
        ClipboardItem(
            kind: .image, createdAt: date,
            sourceAppName: sourceName, sourceAppBundleID: sourceBundleID, contentHash: contentHash,
            imageWidth: width, imageHeight: height, byteSize: png.count
        )
    }

    private static func makeThumbnail(_ image: CGImage) -> CGImage? {
        let scale = min(1, 320.0 / CGFloat(max(image.width, image.height)))
        let width = max(1, Int((CGFloat(image.width) * scale).rounded()))
        let height = max(1, Int((CGFloat(image.height) * scale).rounded()))
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: colorSpace, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
              ) else { return nil }
        let rect = CGRect(x: 0, y: 0, width: width, height: height)
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(rect)
        context.interpolationQuality = .high
        context.draw(image, in: rect)
        return context.makeImage()
    }

    private static func encode(_ image: CGImage, as type: UTType, options: [CFString: Any] = [:]) -> Data? {
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, type.identifier as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(destination, image, options as CFDictionary)
        return CGImageDestinationFinalize(destination) ? output as Data : nil
    }
}
