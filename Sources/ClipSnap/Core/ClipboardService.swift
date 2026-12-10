import AppKit
import Combine
import Foundation
import OSLog

@MainActor
package final class ClipboardService: ClipboardServiceProtocol {
    private static let logger = Logger(subsystem: "com.clipsnap.app", category: "clipboard")

    private let store: SQLiteClipboardStore?
    private let settingsStore: SettingsStoreProtocol
    private let monitor: ClipboardMonitor
    private let pasteController: PasteController
    private let subject = CurrentValueSubject<[ClipboardItem], Never>([])
    // Only fingerprints are cached. Full-size image data stays on disk.
    private let imageHashes = NSCache<NSString, NSString>()
    private var settingsObservation: AnyCancellable?

    package var itemsPublisher: AnyPublisher<[ClipboardItem], Never> { subject.eraseToAnyPublisher() }
    package var currentItems: [ClipboardItem] { subject.value }
    package var isMonitoringPaused: Bool {
        get { monitor.isPaused }
        set { monitor.isPaused = newValue }
    }

    convenience init(settingsStore: SettingsStoreProtocol, permissionService: PermissionServiceProtocol) {
        let store: SQLiteClipboardStore?
        do {
            store = try SQLiteClipboardStore(directory: SQLiteClipboardStore.applicationSupportDirectory())
        } catch {
            Self.logger.error("Could not open clipboard history: \(error.localizedDescription, privacy: .private)")
            store = nil
        }
        self.init(settingsStore: settingsStore, permissionService: permissionService, store: store, pasteboard: .general)
    }

    package init(
        settingsStore: SettingsStoreProtocol,
        permissionService: PermissionServiceProtocol,
        store: SQLiteClipboardStore?,
        pasteboard: NSPasteboard
    ) {
        self.store = store
        self.settingsStore = settingsStore
        monitor = ClipboardMonitor(pasteboard: pasteboard)
        pasteController = PasteController(pasteboard: pasteboard, monitor: monitor, permissionService: permissionService)
        imageHashes.countLimit = 32

        mutateHistory { try $0.trim(maxCount: settingsStore.settings.maxHistoryCount) }
        settingsObservation = settingsStore.settingsPublisher
            .map(\.maxHistoryCount)
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] limit in
                self?.mutateHistory { try $0.trim(maxCount: limit) }
            }
    }

    package func startMonitoring() {
        pasteController.startTrackingFrontmostApp()
        guard store != nil else { return }
        monitor.start { [weak self] in await self?.pollClipboard() }
    }

    package func stopMonitoring() {
        monitor.stop()
        pasteController.stopTrackingFrontmostApp()
    }

    func rememberPasteTarget() {
        pasteController.rememberPasteTarget()
    }

    package func pollClipboard() async {
        guard let store,
              let entry = monitor.readChange(ignoreSensitive: settingsStore.settings.ignoreConcealedContent)
        else { return }
        do {
            switch entry.content {
            case .text(let text):
                guard try record(text, from: entry, in: store) else { return }
            case .image(let data, let fallback):
                if try await !recordImage(data, from: entry, in: store) {
                    guard !Task.isCancelled, try record(fallback, from: entry, in: store) else { return }
                }
            case .files(let paths):
                // NUL cannot occur in a filesystem path.
                let hash = ClipboardEntry.digest(Data(paths.joined(separator: "\0").utf8), kind: .file)
                let item = ClipboardItem(
                    kind: .file, createdAt: entry.date,
                    sourceAppName: entry.sourceName, sourceAppBundleID: entry.sourceBundleID,
                    contentHash: hash, filePaths: paths
                )
                try store.insert(item, maxCount: settingsStore.settings.maxHistoryCount)
            }
            subject.send(try store.items())
        } catch {
            Self.logger.error("Could not import clipboard item: \(error.localizedDescription, privacy: .private)")
        }
    }

    private func record(_ text: ClipboardText, from entry: ClipboardEntry, in store: SQLiteClipboardStore) throws -> Bool {
        guard let summary = text.summary else { return false }
        let item = ClipboardItem(
            kind: .text, createdAt: entry.date,
            sourceAppName: entry.sourceName, sourceAppBundleID: entry.sourceBundleID,
            contentHash: ClipboardEntry.digest(Data(summary.utf8), kind: .text),
            textContent: summary, isCodeLike: summary.contains("\n") && (
                summary.contains("    ") || summary.contains("\t") || summary.contains("{")
            )
        )
        try store.insert(item, rtf: text.rtf, html: text.html, maxCount: settingsStore.settings.maxHistoryCount)
        return true
    }

    private func recordImage(_ data: Data, from entry: ClipboardEntry, in store: SQLiteClipboardStore) async throws -> Bool {
        let fingerprint = await Task.detached(priority: .utility) {
            ClipboardEntry.digest(data, kind: .image)
        }.value
        guard !Task.isCancelled else { return false }
        // A PNG previously exported by ClipSnap can match its stored digest directly.
        let knownHash = imageHashes.object(forKey: fingerprint as NSString).map { $0 as String } ?? fingerprint
        if try store.promote(hash: knownHash, at: entry.date) != nil {
            return true
        }

        let image = await Task.detached(priority: .utility) {
            autoreleasepool { ClipboardImage(data: data) }
        }.value
        guard !Task.isCancelled, let image else { return false }
        let item = image.historyItem(sourceName: entry.sourceName, sourceBundleID: entry.sourceBundleID, date: entry.date)
        try store.insert(item, image: image, maxCount: settingsStore.settings.maxHistoryCount)
        imageHashes.setObject(image.contentHash as NSString, forKey: fingerprint as NSString)
        return true
    }

    package func loadThumbnail(for item: ClipboardItem) -> NSImage? {
        guard item.kind == .image, let store else { return nil }
        return NSImage(contentsOf: store.thumbnailURL(for: item.id))
    }

    package func loadFullImage(for item: ClipboardItem) -> NSImage? {
        guard item.kind == .image, let store else { return nil }
        return NSImage(contentsOf: store.imageURL(for: item.id))
    }

    package func togglePin(itemID: UUID) {
        mutateHistory { try $0.togglePin(id: itemID, maxCount: settingsStore.settings.maxHistoryCount) }
    }

    package func delete(itemID: UUID) {
        mutateHistory { try $0.delete(id: itemID) }
    }

    package func clearUnpinnedHistory() {
        monitor.discardPendingRead()
        imageHashes.removeAllObjects()
        mutateHistory { try $0.clearUnpinned() }
    }

    package func paste(item: ClipboardItem, plainTextOnly: Bool) async -> PasteOutcome {
        guard let changeCount = write(item, plainTextOnly: plainTextOnly) else { return .failed("无法写入剪贴板") }
        return await pasteController.returnToTarget(
            pasteController.previousApp,
            autoPaste: settingsStore.settings.autoPasteEnabled, changeCount: changeCount
        )
    }

    package func copyOnly(item: ClipboardItem, plainTextOnly: Bool) -> PasteOutcome {
        guard write(item, plainTextOnly: plainTextOnly) != nil else { return .failed("无法写入剪贴板") }
        return .copiedOnly(reason: nil)
    }

    package func saveEditedImage(
        _ image: NSImage,
        sourceItemID: UUID?,
        autoPaste: Bool
    ) async -> (item: ClipboardItem?, outcome: PasteOutcome) {
        guard let store else { return (nil, .failed("剪贴板历史数据库不可用")) }
        let previousApp = pasteController.previousApp
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil),
              let image = await Task.detached(priority: .userInitiated, operation: {
                  autoreleasepool { ClipboardImage(image: cgImage) }
              }).value else { return (nil, .failed("无法编码图片")) }

        let candidate = image.historyItem(
            sourceName: sourceItemID == nil ? "ClipSnap 截图" : "ClipSnap 标注",
            sourceBundleID: Bundle.main.bundleIdentifier ?? "com.clipsnap.app"
        )
        let saved: ClipboardItem?
        do {
            try store.insert(candidate, image: image, maxCount: settingsStore.settings.maxHistoryCount, deduplicate: false)
            let items = try store.items()
            subject.send(items)
            saved = items.first { $0.id == candidate.id }
        } catch {
            return (nil, .failed(error.localizedDescription))
        }

        guard let changeCount = writePNG(image.png) else { return (saved, .failed("无法写入剪贴板")) }
        if autoPaste {
            let outcome = await pasteController.returnToTarget(
                previousApp,
                autoPaste: settingsStore.settings.autoPasteEnabled, changeCount: changeCount
            )
            return (saved, outcome)
        }
        return (saved, .copiedOnly(reason: saved == nil ? nil : "已存入历史"))
    }

    private func mutateHistory(_ operation: (SQLiteClipboardStore) throws -> Void) {
        guard let store else { return }
        do {
            try operation(store)
            let items = try store.items()
            if items != subject.value { subject.send(items) }
        } catch {
            Self.logger.error("Could not update clipboard history: \(error.localizedDescription, privacy: .private)")
        }
    }

    private func write(_ item: ClipboardItem, plainTextOnly: Bool) -> Int? {
        switch item.kind {
        case .text:
            guard let text = item.textContent else { return nil }
            let pasteboardItem = NSPasteboardItem()
            guard pasteboardItem.setString(text, forType: .string) else { return nil }
            if !plainTextOnly, let richText = try? store?.richText(for: item.id) {
                if let rtf = richText.rtf { pasteboardItem.setData(rtf, forType: .rtf) }
                if let html = richText.html { pasteboardItem.setData(html, forType: .html) }
            }
            return pasteController.write([pasteboardItem])
        case .image:
            guard let url = store?.imageURL(for: item.id),
                  let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
            return writePNG(data)
        case .file:
            guard let paths = item.filePaths, !paths.isEmpty else { return nil }
            if plainTextOnly {
                return pasteController.write([paths.joined(separator: "\n") as NSString])
            }
            return pasteController.write(paths.map { URL(fileURLWithPath: $0) as NSURL })
        }
    }

    private func writePNG(_ data: Data) -> Int? {
        let item = NSPasteboardItem()
        guard item.setData(data, forType: .png) else { return nil }
        return pasteController.write([item])
    }
}
