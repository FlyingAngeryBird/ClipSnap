import Foundation

public enum ClipboardContentKind: String, Codable, Sendable, CaseIterable {
    case text
    case image
    case file
}

public enum ClipboardFilter: String, CaseIterable, Identifiable, Sendable {
    case all = "全部"
    case text = "文本"
    case image = "图片"
    case pinned = "置顶"

    public var id: String { rawValue }

    public var sfSymbolName: String {
        switch self {
        case .all: return "sparkles.rectangle.stack"
        case .text: return "text.alignleft"
        case .image: return "photo.on.rectangle.angled"
        case .pinned: return "pin.fill"
        }
    }
}

public struct ParsedColorSwatch: Hashable, Sendable {
    public let hexLabel: String
    public let red: Double
    public let green: Double
    public let blue: Double
}

public struct ClipboardItem: Identifiable, Hashable, Codable, Sendable {
    private static let fallbackDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "MM-dd HH:mm"
        return formatter
    }()

    public let id: UUID
    public let kind: ClipboardContentKind
    public var createdAt: Date
    public var isPinned: Bool
    public var sourceAppName: String?
    public var sourceAppBundleID: String?
    public var contentHash: String

    // Text payload
    public var textContent: String?
    public var isCodeLike: Bool

    // Image payload (lazy loaded from disk or in-memory cache by backend)
    public var imageFilePath: String?
    public var thumbnailFilePath: String?
    public var imageWidth: Int?
    public var imageHeight: Int?
    public var byteSize: Int?

    // File payload
    public var filePaths: [String]?

    public init(
        id: UUID = UUID(),
        kind: ClipboardContentKind,
        createdAt: Date = Date(),
        isPinned: Bool = false,
        sourceAppName: String? = nil,
        sourceAppBundleID: String? = nil,
        contentHash: String,
        textContent: String? = nil,
        isCodeLike: Bool = false,
        imageFilePath: String? = nil,
        thumbnailFilePath: String? = nil,
        imageWidth: Int? = nil,
        imageHeight: Int? = nil,
        byteSize: Int? = nil,
        filePaths: [String]? = nil
    ) {
        self.id = id
        self.kind = kind
        self.createdAt = createdAt
        self.isPinned = isPinned
        self.sourceAppName = sourceAppName
        self.sourceAppBundleID = sourceAppBundleID
        self.contentHash = contentHash
        self.textContent = textContent
        self.isCodeLike = isCodeLike
        self.imageFilePath = imageFilePath
        self.thumbnailFilePath = thumbnailFilePath
        self.imageWidth = imageWidth
        self.imageHeight = imageHeight
        self.byteSize = byteSize
        self.filePaths = filePaths
    }

    public var previewTitle: String {
        switch kind {
        case .text:
            let prefixSample = String((textContent ?? "").prefix(240))
            let trimmed = prefixSample
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "\n", with: " ")
            return trimmed.isEmpty ? "空白文本" : trimmed
        case .image:
            if let w = imageWidth, let h = imageHeight {
                return "截图 / 图片 \(w) × \(h)"
            }
            return "剪贴板图片"
        case .file:
            guard let paths = filePaths, !paths.isEmpty else { return "文件" }
            let first = URL(fileURLWithPath: paths[0]).lastPathComponent
            return paths.count == 1 ? first : "\(first) 等 \(paths.count) 个文件"
        }
    }

    public var characterCount: Int {
        textContent?.count ?? 0
    }

    public var resolutionLabel: String? {
        guard let w = imageWidth, let h = imageHeight else { return nil }
        return "\(w) × \(h) px"
    }

    public var compactResolutionLabel: String? {
        guard let w = imageWidth, let h = imageHeight else { return nil }
        return "\(w) × \(h)"
    }

    /// Zero-allocation fast byte size formatting for 120Hz scrolling.
    public var formattedByteSize: String? {
        guard let byteSize, byteSize > 0 else { return nil }
        if byteSize < 1024 {
            return "\(byteSize) B"
        }
        let kb = Double(byteSize) / 1024.0
        if kb < 1024 {
            return "\(Int(round(kb))) KB"
        }
        let mb = kb / 1024.0
        return String(format: "%.1f MB", mb)
    }

    /// Fast O(1) hex color detection (`#RGB`, `#RRGGBB`, `#RRGGBBAA`).
    public var detectedHexColor: ParsedColorSwatch? {
        guard kind == .text, let raw = textContent, raw.utf8.count <= 24 else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.first == "#" else { return nil }
        let hex = String(trimmed.dropFirst())
        let count = hex.count
        guard count == 3 || count == 6 || count == 8 else { return nil }
        guard hex.utf8.allSatisfy({
            ($0 >= 48 && $0 <= 57) || ($0 >= 65 && $0 <= 70) || ($0 >= 97 && $0 <= 102)
        }) else { return nil }

        let normalized: String
        if count == 3 {
            let chars = Array(hex)
            normalized = String([chars[0], chars[0], chars[1], chars[1], chars[2], chars[2]])
        } else {
            normalized = String(hex.prefix(6))
        }
        guard let value = UInt32(normalized, radix: 16) else { return nil }
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        return ParsedColorSwatch(hexLabel: trimmed.uppercased(), red: r, green: g, blue: b)
    }

    /// Fast O(1) single-URL host inspection (checks at most first 180 chars).
    public var detectedURLHost: String? {
        guard kind == .text, !isCodeLike, let raw = textContent, raw.utf8.count <= 512 else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.contains(where: { $0.isWhitespace || $0.isNewline }) else { return nil }
        let lower = String(trimmed.prefix(12)).lowercased()
        guard lower.hasPrefix("https://") || lower.hasPrefix("http://") else { return nil }
        return URL(string: trimmed)?.host
    }

    public func relativeTimeLabel(now: Date = Date()) -> String {
        let interval = max(0, now.timeIntervalSince(createdAt))
        if interval < 15 { return "刚刚" }
        if interval < 60 { return "\(Int(interval))秒前" }
        if interval < 3600 { return "\(Int(interval / 60))分钟前" }
        if interval < 86400 { return "\(Int(interval / 3600))小时前" }
        let days = Int(interval / 86400)
        if days < 7 { return "\(days)天前" }
        return Self.fallbackDateFormatter.string(from: createdAt)
    }

    public func matches(query: String, filter: ClipboardFilter) -> Bool {
        switch filter {
        case .all:
            break
        case .text:
            if kind != .text { return false }
        case .image:
            if kind != .image { return false }
        case .pinned:
            if !isPinned { return false }
        }

        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return true }
        let needle = trimmed.lowercased()

        if let text = textContent, text.lowercased().contains(needle) {
            return true
        }
        if let app = sourceAppName, app.lowercased().contains(needle) {
            return true
        }
        if let res = resolutionLabel, res.lowercased().contains(needle) {
            return true
        }
        if let paths = filePaths, paths.contains(where: { $0.lowercased().contains(needle) }) {
            return true
        }
        if kind == .image && ("图片截图pngscreenshot".contains(needle)) {
            return true
        }
        return false
    }
}
