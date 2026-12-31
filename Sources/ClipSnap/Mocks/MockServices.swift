import AppKit
import Combine
import Foundation

// MARK: - Default Native Image Render Service (Reusable by Codex Backend)

@MainActor
public final class DefaultImageRenderService: ImageRenderServiceProtocol {
    public init() {}

    public func renderFinalImage(from document: AnnotationDocument) -> NSImage {
        AnnotationRenderer.renderFinalImage(from: document)
    }

    public func exportPNGData(from document: AnnotationDocument) -> Data? {
        AnnotationRenderer.pngData(from: document)
    }

    public func saveToFile(document: AnnotationDocument, url: URL) throws {
        guard let data = exportPNGData(from: document) else {
            throw NSError(domain: "ClipSnap.Render", code: -1, userInfo: [NSLocalizedDescriptionKey: "无法生成 PNG 图像数据"])
        }
        try data.write(to: url, options: .atomic)
    }
}

// MARK: - Mock Clipboard Service (Frontend Preview Only)

@MainActor
public final class MockClipboardService: ClipboardServiceProtocol {
    private let subject: CurrentValueSubject<[ClipboardItem], Never>
    private var fullImages: [UUID: NSImage] = [:]
    private var thumbnails: [UUID: NSImage] = [:]

    public var isMonitoringPaused: Bool = false

    public var itemsPublisher: AnyPublisher<[ClipboardItem], Never> {
        subject.eraseToAnyPublisher()
    }

    public var currentItems: [ClipboardItem] {
        subject.value
    }

    public init() {
        let now = Date()

        let screenshotID1 = UUID()
        let screenshotID2 = UUID()

        let img1 = MockSampleArtwork.makeDashboardScreenshot(size: CGSize(width: 960, height: 600))
        let img2 = MockSampleArtwork.makeCodeBugScreenshot(size: CGSize(width: 840, height: 520))

        fullImages[screenshotID1] = img1
        thumbnails[screenshotID1] = MockSampleArtwork.makeThumbnail(from: img1, maxDimension: 280)
        fullImages[screenshotID2] = img2
        thumbnails[screenshotID2] = MockSampleArtwork.makeThumbnail(from: img2, maxDimension: 280)

        let seedItems: [ClipboardItem] = [
            ClipboardItem(
                id: screenshotID1,
                kind: .image,
                createdAt: now.addingTimeInterval(-35),
                isPinned: false,
                sourceAppName: "ClipSnap 截图",
                sourceAppBundleID: "com.clipsnap.app",
                contentHash: "mock-img-dashboard",
                imageWidth: 960,
                imageHeight: 600,
                byteSize: 248_320
            ),
            ClipboardItem(
                kind: .text,
                createdAt: now.addingTimeInterval(-140),
                isPinned: true,
                sourceAppName: "备忘录",
                sourceAppBundleID: "com.apple.Notes",
                contentHash: "mock-pinned-note",
                textContent: "常用会议室 Wi-Fi：Office-5G / 密码请查看 1Password\n设计评审时间：每周四 15:00（腾讯会议号：882-901-442）",
                isCodeLike: false
            ),
            ClipboardItem(
                id: screenshotID2,
                kind: .image,
                createdAt: now.addingTimeInterval(-420),
                isPinned: false,
                sourceAppName: "Safari 浏览器",
                sourceAppBundleID: "com.apple.Safari",
                contentHash: "mock-img-code",
                imageWidth: 840,
                imageHeight: 520,
                byteSize: 184_960
            ),
            ClipboardItem(
                kind: .text,
                createdAt: now.addingTimeInterval(-920),
                isPinned: false,
                sourceAppName: "Cursor",
                sourceAppBundleID: "com.todesktop.cursor",
                contentHash: "mock-code-swift",
                textContent: """
                // SQLite 剪贴板索引查询示例
                SELECT id, kind, text_content, is_pinned, created_at
                FROM clipboard_items
                WHERE text_content LIKE ? OR source_app LIKE ?
                ORDER BY is_pinned DESC, created_at DESC
                LIMIT 100;
                """,
                isCodeLike: true
            ),
            ClipboardItem(
                kind: .text,
                createdAt: now.addingTimeInterval(-1350),
                isPinned: false,
                sourceAppName: "Figma",
                sourceAppBundleID: "com.figma.Desktop",
                contentHash: "mock-hex-color",
                textContent: "#4575F7",
                isCodeLike: false
            ),
            ClipboardItem(
                kind: .text,
                createdAt: now.addingTimeInterval(-1800),
                isPinned: false,
                sourceAppName: "Safari 浏览器",
                sourceAppBundleID: "com.apple.Safari",
                contentHash: "mock-hig-url",
                textContent: "https://developer.apple.com/design/human-interface-guidelines",
                isCodeLike: false
            ),
            ClipboardItem(
                kind: .text,
                createdAt: now.addingTimeInterval(-2600),
                isPinned: false,
                sourceAppName: "微信",
                sourceAppBundleID: "com.tencent.xinWeChat",
                contentHash: "mock-chat-text",
                textContent: "这个截图上帮我圈一下右上角的导出按钮，顺便把左下角手机号打个码再发客户，谢啦！",
                isCodeLike: false
            ),
            ClipboardItem(
                kind: .file,
                createdAt: now.addingTimeInterval(-5400),
                isPinned: false,
                sourceAppName: "访达",
                sourceAppBundleID: "com.apple.finder",
                contentHash: "mock-files",
                filePaths: [
                    "/Users/example/Documents/ReleaseNotes.md",
                    "/Users/example/Documents/DesignPreview.png"
                ]
            )
        ]

        self.subject = CurrentValueSubject(seedItems)
    }

    public func startMonitoring() {}
    public func stopMonitoring() {}

    public func loadThumbnail(for item: ClipboardItem) -> NSImage? {
        thumbnails[item.id] ?? fullImages[item.id]
    }

    public func loadFullImage(for item: ClipboardItem) -> NSImage? {
        fullImages[item.id]
    }

    public func togglePin(itemID: UUID) {
        var items = subject.value
        guard let idx = items.firstIndex(where: { $0.id == itemID }) else { return }
        items[idx].isPinned.toggle()
        subject.send(items)
    }

    public func delete(itemID: UUID) {
        var items = subject.value
        items.removeAll { $0.id == itemID }
        fullImages.removeValue(forKey: itemID)
        thumbnails.removeValue(forKey: itemID)
        subject.send(items)
    }

    public func clearUnpinnedHistory() {
        let kept = subject.value.filter(\.isPinned)
        let keptIDs = Set(kept.map(\.id))
        fullImages = fullImages.filter { keptIDs.contains($0.key) }
        thumbnails = thumbnails.filter { keptIDs.contains($0.key) }
        subject.send(kept)
    }

    public func paste(item: ClipboardItem, plainTextOnly: Bool) async -> PasteOutcome {
        writeToSystemPasteboard(item: item, plainTextOnly: plainTextOnly)
        return .copiedOnly(reason: "预览模式已写入系统剪贴板，可按 ⌘V 粘贴")
    }

    public func copyOnly(item: ClipboardItem, plainTextOnly: Bool) -> PasteOutcome {
        writeToSystemPasteboard(item: item, plainTextOnly: plainTextOnly)
        return .copiedOnly(reason: nil)
    }

    public func saveEditedImage(
        _ image: NSImage,
        sourceItemID: UUID?,
        autoPaste: Bool
    ) async -> (item: ClipboardItem?, outcome: PasteOutcome) {
        let newID = UUID()
        fullImages[newID] = image
        thumbnails[newID] = MockSampleArtwork.makeThumbnail(from: image, maxDimension: 280)

        let pngBytes = image.tiffRepresentation?.count ?? 120_000
        let newItem = ClipboardItem(
            id: newID,
            kind: .image,
            createdAt: Date(),
            isPinned: false,
            sourceAppName: sourceItemID == nil ? "ClipSnap 截图" : "ClipSnap 标注",
            sourceAppBundleID: "com.clipsnap.app",
            contentHash: "edited-\(newID.uuidString)",
            imageWidth: Int(round(image.size.width)),
            imageHeight: Int(round(image.size.height)),
            byteSize: pngBytes
        )

        var items = subject.value
        items.insert(newItem, at: 0)
        subject.send(items)

        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects([image])

        if autoPaste {
            return (newItem, .copiedOnly(reason: "已存入历史并写入剪贴板，按 ⌘V 即可发送"))
        } else {
            return (newItem, .copiedOnly(reason: "已存入历史"))
        }
    }

    private func writeToSystemPasteboard(item: ClipboardItem, plainTextOnly: Bool) {
        let pb = NSPasteboard.general
        pb.clearContents()
        switch item.kind {
        case .text:
            pb.setString(item.textContent ?? "", forType: .string)
        case .image:
            if let img = fullImages[item.id] {
                pb.writeObjects([img])
            }
        case .file:
            let urls = (item.filePaths ?? []).map { URL(fileURLWithPath: $0) as NSURL }
            if plainTextOnly {
                pb.setString((item.filePaths ?? []).joined(separator: "\n"), forType: .string)
            } else {
                pb.writeObjects(urls)
            }
        }
    }
}

// MARK: - Mock Capture Service

@MainActor
public final class MockCaptureService: CaptureServiceProtocol {
    public init() {}

    public func captureActiveScreen() async throws -> ScreenCaptureSnapshot {
        let screen = NSScreen.screenAtMouseLocation() ?? NSScreen.main
        let frame = screen?.frame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let scale = screen?.backingScaleFactor ?? 2.0
        let sample = MockSampleArtwork.makeSimulatedDesktop(size: frame.size)
        return ScreenCaptureSnapshot(image: sample, screenFrame: frame, scaleFactor: scale)
    }
}

// MARK: - Mock HotKey / Permission / Settings Services

@MainActor
public final class MockHotKeyService: HotKeyServiceProtocol {
    public init() {}

    public func register(
        historyShortcut: HotKeyShortcut,
        captureShortcut: HotKeyShortcut,
        handler: @escaping @MainActor (HotKeyAction) -> Void
    ) {
        // Implemented by Codex backend using Carbon RegisterEventHotKey
    }

    public func unregisterAll() {}
}

@MainActor
public final class MockPermissionService: PermissionServiceProtocol {
    public init() {}

    public func accessibilityStatus() -> PermissionStatus { .denied }
    public func screenRecordingStatus() -> PermissionStatus { .denied }

    public func requestAccessibilityPermission() {
        HUDToastPresenter.shared.show("前端预览态：真实权限检测由 Core 后端接入", symbolName: "info.circle.fill")
    }

    public func requestScreenRecordingPermission() {
        HUDToastPresenter.shared.show("前端预览态：真实屏幕录制权限由 Core 后端接入", symbolName: "info.circle.fill")
    }
}

@MainActor
public final class MockSettingsStore: SettingsStoreProtocol {
    private let subject: CurrentValueSubject<AppSettings, Never>

    public var settings: AppSettings {
        get { subject.value }
        set { subject.send(newValue) }
    }

    public var settingsPublisher: AnyPublisher<AppSettings, Never> {
        subject.eraseToAnyPublisher()
    }

    public init(initial: AppSettings = AppSettings()) {
        self.subject = CurrentValueSubject(initial)
    }

    public func resetToDefaults() {
        subject.send(AppSettings())
    }
}

// MARK: - Procedural Sample Screenshots for Rich Immediate UI Preview

enum MockSampleArtwork {
    static func makeDashboardScreenshot(size: CGSize) -> NSImage {
        let image = NSImage(size: size)
        image.lockFocus()
        defer { image.unlockFocus() }

        let bounds = CGRect(origin: .zero, size: size)
        NSColor(srgbRed: 0.10, green: 0.11, blue: 0.15, alpha: 1).setFill()
        bounds.fill()

        // Top window chrome
        NSColor(srgbRed: 0.15, green: 0.17, blue: 0.22, alpha: 1).setFill()
        NSBezierPath(rect: CGRect(x: 0, y: size.height - 44, width: size.width, height: 44)).fill()

        // Traffic lights
        let dots: [(CGFloat, NSColor)] = [
            (22, NSColor(srgbRed: 1, green: 0.37, blue: 0.34, alpha: 1)),
            (42, NSColor(srgbRed: 1, green: 0.74, blue: 0.18, alpha: 1)),
            (62, NSColor(srgbRed: 0.16, green: 0.79, blue: 0.25, alpha: 1))
        ]
        for (x, col) in dots {
            col.setFill()
            NSBezierPath(ovalIn: CGRect(x: x, y: size.height - 28, width: 12, height: 12)).fill()
        }

        drawText("ClipSnap 性能看板 · 样例截图（按 E 进入标注测试）", at: CGPoint(x: 92, y: size.height - 30), size: 14, weight: .semibold, color: .white)

        // Export button on top right (great target for arrow annotation!)
        let exportRect = CGRect(x: size.width - 132, y: size.height - 35, width: 108, height: 26)
        NSColor(srgbRed: 0.0, green: 0.48, blue: 1.0, alpha: 1).setFill()
        NSBezierPath(roundedRect: exportRect, xRadius: 6, yRadius: 6).fill()
        drawText("导出报告 ↗", at: CGPoint(x: exportRect.minX + 18, y: exportRect.minY + 5), size: 12.5, weight: .semibold, color: .white)

        // Metric cards
        let cards: [(String, String, NSColor)] = [
            ("常驻内存", "24.6 MB", NSColor(srgbRed: 0.20, green: 0.78, blue: 0.35, alpha: 1)),
            ("热键响应", "18 ms", NSColor(srgbRed: 0.0, green: 0.48, blue: 1.0, alpha: 1)),
            ("今日剪贴", "128 次", NSColor(srgbRed: 1.0, green: 0.58, blue: 0.0, alpha: 1))
        ]
        let cardW = (size.width - 96) / 3
        for (idx, card) in cards.enumerated() {
            let rect = CGRect(x: 28 + CGFloat(idx) * (cardW + 20), y: size.height - 190, width: cardW, height: 112)
            NSColor(srgbRed: 0.16, green: 0.18, blue: 0.24, alpha: 1).setFill()
            NSBezierPath(roundedRect: rect, xRadius: 12, yRadius: 12).fill()
            drawText(card.0, at: CGPoint(x: rect.minX + 18, y: rect.maxY - 34), size: 13, weight: .medium, color: .lightGray)
            drawText(card.1, at: CGPoint(x: rect.minX + 18, y: rect.minY + 26), size: 28, weight: .bold, color: card.2)
        }

        // Mock chart container
        let chartRect = CGRect(x: 28, y: 88, width: size.width - 56, height: size.height - 306)
        NSColor(srgbRed: 0.14, green: 0.16, blue: 0.21, alpha: 1).setFill()
        NSBezierPath(roundedRect: chartRect, xRadius: 12, yRadius: 12).fill()
        drawText("内存趋势（24h）", at: CGPoint(x: chartRect.minX + 20, y: chartRect.maxY - 34), size: 14, weight: .semibold, color: .white)

        let bars: [CGFloat] = [0.34, 0.42, 0.38, 0.56, 0.48, 0.44, 0.62, 0.51, 0.39, 0.45, 0.41, 0.36]
        let barAreaW = chartRect.width - 60
        let barStep = barAreaW / CGFloat(bars.count)
        for (i, ratio) in bars.enumerated() {
            let h = (chartRect.height - 84) * ratio
            let barRect = CGRect(x: chartRect.minX + 30 + CGFloat(i) * barStep, y: chartRect.minY + 26, width: barStep * 0.58, height: h)
            NSColor(srgbRed: 0.24, green: 0.58, blue: 1.0, alpha: 0.85).setFill()
            NSBezierPath(roundedRect: barRect, xRadius: 5, yRadius: 5).fill()
        }

        // Sensitive info row at bottom left (great for testing Mosaic / Blur!)
        drawText("联系人：张先生  138-0013-8000  |  API Key: sk-demo-9821-xxxx", at: CGPoint(x: 32, y: 36), size: 13.5, weight: .medium, color: NSColor(white: 0.82, alpha: 1))

        return image
    }

    static func makeCodeBugScreenshot(size: CGSize) -> NSImage {
        let image = NSImage(size: size)
        image.lockFocus()
        defer { image.unlockFocus() }

        NSColor(srgbRed: 0.97, green: 0.98, blue: 0.99, alpha: 1).setFill()
        CGRect(origin: .zero, size: size).fill()

        NSColor(srgbRed: 0.92, green: 0.93, blue: 0.96, alpha: 1).setFill()
        NSBezierPath(rect: CGRect(x: 0, y: size.height - 46, width: size.width, height: 46)).fill()
        drawText("需求评审文档 · 样例白底截图", at: CGPoint(x: 24, y: size.height - 32), size: 15, weight: .bold, color: .black)

        let card = CGRect(x: 28, y: 40, width: size.width - 56, height: size.height - 110)
        NSColor.white.setFill()
        NSBezierPath(roundedRect: card, xRadius: 12, yRadius: 12).fill()
        NSColor(white: 0.86, alpha: 1).setStroke()
        NSBezierPath(roundedRect: card, xRadius: 12, yRadius: 12).stroke()

        let lines = [
            "1. 剪贴板浮窗支持 ⌥V 秒开，键盘上下切换 + 回车直接粘贴",
            "2. 截图后可直接画箭头、方框、序号 ①②③、常用符号与文字",
            "3. 敏感信息支持马赛克或高斯模糊一键打码，防止隐私泄露",
            "4. 编辑完成按 Enter 自动进入历史记录并写入系统剪贴板"
        ]
        for (idx, line) in lines.enumerated() {
            drawText(
                line,
                at: CGPoint(x: card.minX + 28, y: card.maxY - 64 - CGFloat(idx) * 52),
                size: 16,
                weight: .medium,
                color: NSColor(white: 0.16, alpha: 1)
            )
        }

        drawText("提示：试试用荧光高亮 (H)、序号 (N) 或马赛克 (M) 工具在这张图上标注！", at: CGPoint(x: card.minX + 28, y: card.minY + 38), size: 13.5, weight: .semibold, color: NSColor(srgbRed: 0.0, green: 0.45, blue: 0.95, alpha: 1))

        return image
    }

    static func makeSimulatedDesktop(size: CGSize) -> NSImage {
        let image = NSImage(size: size)
        image.lockFocus()
        defer { image.unlockFocus() }

        let gradient = NSGradient(
            starting: NSColor(srgbRed: 0.13, green: 0.18, blue: 0.30, alpha: 1),
            ending: NSColor(srgbRed: 0.22, green: 0.15, blue: 0.32, alpha: 1)
        )
        gradient?.draw(in: CGRect(origin: .zero, size: size), angle: -35)

        let cardW = min(920, size.width * 0.66)
        let cardH = min(560, size.height * 0.64)
        let cardOrigin = CGPoint(x: (size.width - cardW) / 2, y: (size.height - cardH) / 2)
        let sample = makeDashboardScreenshot(size: CGSize(width: cardW, height: cardH))
        sample.draw(in: CGRect(origin: cardOrigin, size: CGSize(width: cardW, height: cardH)))

        drawText("模拟桌面画布（后端接入 ScreenCaptureKit 后将实时抓取真实屏幕）", at: CGPoint(x: cardOrigin.x, y: cardOrigin.y - 34), size: 14, weight: .medium, color: NSColor(white: 0.92, alpha: 0.9))

        return image
    }

    static func makeThumbnail(from image: NSImage, maxDimension: CGFloat) -> NSImage {
        let src = image.size
        guard src.width > 0, src.height > 0 else { return image }
        let ratio = min(maxDimension / src.width, maxDimension / src.height, 1.0)
        let target = CGSize(width: max(1, round(src.width * ratio)), height: max(1, round(src.height * ratio)))
        let thumb = NSImage(size: target)
        thumb.lockFocus()
        image.draw(in: CGRect(origin: .zero, size: target), from: .zero, operation: .copy, fraction: 1.0)
        thumb.unlockFocus()
        return thumb
    }

    private static func drawText(_ text: String, at point: CGPoint, size: CGFloat, weight: NSFont.Weight, color: NSColor) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: size, weight: weight),
            .foregroundColor: color
        ]
        (text as NSString).draw(at: point, withAttributes: attrs)
    }
}
