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
        case .all: return "square.grid.2x2"
        case .text: return "doc.text"
        case .image: return "photo"
        case .pinned: return "pin.fill"
        }
    }
}

public struct ClipboardItem: Identifiable, Hashable, Codable, Sendable {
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
            let trimmed = (textContent ?? "")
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

    public var formattedByteSize: String? {
        guard let byteSize else { return nil }
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(byteSize))
    }

    public func relativeTimeLabel(now: Date = Date()) -> String {
        let interval = max(0, now.timeIntervalSince(createdAt))
        if interval < 15 { return "刚刚" }
        if interval < 60 { return "\(Int(interval))秒前" }
        if interval < 3600 { return "\(Int(interval / 60))分钟前" }
        if interval < 86400 { return "\(Int(interval / 3600))小时前" }
        let days = Int(interval / 86400)
        if days < 7 { return "\(days)天前" }
        let formatter = DateFormatter()
        formatter.dateFormat = "MM-dd HH:mm"
        return formatter.string(from: createdAt)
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
