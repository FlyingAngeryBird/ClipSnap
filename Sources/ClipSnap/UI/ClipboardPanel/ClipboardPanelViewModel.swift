import AppKit
import Combine
import Foundation

@MainActor
public final class ClipboardPanelViewModel: ObservableObject {
    @Published public var searchQuery: String = "" {
        didSet {
            if oldValue != searchQuery {
                rebuildFilteredItems()
            }
        }
    }
    @Published public var selectedFilter: ClipboardFilter = .all {
        didSet {
            if oldValue != selectedFilter {
                rebuildFilteredItems()
            }
        }
    }
    @Published public var items: [ClipboardItem] = [] {
        didSet {
            rebuildCounts()
            rebuildFilteredItems()
        }
    }
    @Published public private(set) var filteredItems: [ClipboardItem] = []
    @Published public var selectedItemID: UUID?
    @Published public var autoPasteEnabled: Bool = true
    @Published public var isPanelPinned: Bool = false
    @Published public var quickLookItemID: UUID?
    @Published public private(set) var presentationTimestamp: Date = Date()

    private var cachedCounts: [ClipboardFilter: Int] = [:]
    private let clipboardService: ClipboardServiceProtocol
    private let settingsStore: SettingsStoreProtocol
    private var cancellables = Set<AnyCancellable>()
    private let thumbnailCache: NSCache<NSUUID, NSImage> = {
        let cache = NSCache<NSUUID, NSImage>()
        cache.countLimit = 80
        return cache
    }()

    var onWillPaste: (() -> Void)?
    public var onRequestClose: (() -> Void)?
    public var onRequestEditImage: ((ClipboardItem, NSImage) -> Void)?
    public var onRequestCapture: (() -> Void)?
    public var onRequestSettings: (() -> Void)?

    public init(
        clipboardService: ClipboardServiceProtocol,
        settingsStore: SettingsStoreProtocol
    ) {
        self.clipboardService = clipboardService
        self.settingsStore = settingsStore
        self.items = clipboardService.currentItems
        self.autoPasteEnabled = settingsStore.settings.autoPasteEnabled

        rebuildCounts()
        rebuildFilteredItems()

        clipboardService.itemsPublisher
            .receive(on: RunLoop.main)
            .sink { [weak self] newItems in
                self?.items = newItems
            }
            .store(in: &cancellables)

        settingsStore.settingsPublisher
            .receive(on: RunLoop.main)
            .sink { [weak self] settings in
                self?.autoPasteEnabled = settings.autoPasteEnabled
            }
            .store(in: &cancellables)
    }

    public var selectedItem: ClipboardItem? {
        guard let selectedItemID else { return filteredItems.first }
        return filteredItems.first(where: { $0.id == selectedItemID }) ?? filteredItems.first
    }

    public var quickLookItem: ClipboardItem? {
        guard let quickLookItemID else { return nil }
        return filteredItems.first(where: { $0.id == quickLookItemID })
    }

    public func count(for filter: ClipboardFilter) -> Int {
        cachedCounts[filter] ?? 0
    }

    public func thumbnail(for item: ClipboardItem) -> NSImage? {
        let key = item.id as NSUUID
        if let cached = thumbnailCache.object(forKey: key) {
            return cached
        }
        guard let loaded = clipboardService.loadThumbnail(for: item) else { return nil }
        thumbnailCache.setObject(loaded, forKey: key)
        return loaded
    }

    public func fullImage(for item: ClipboardItem) -> NSImage? {
        clipboardService.loadFullImage(for: item)
    }

    public func clearPreviewCache() {
        thumbnailCache.removeAllObjects()
        AppIconCache.shared.clear()
    }

    public func prepareForPresentation() {
        if !searchQuery.isEmpty {
            searchQuery = ""
        }
        quickLookItemID = nil
        presentationTimestamp = Date()
        reconcileSelection()
    }

    public func toggleQuickLookForSelected() {
        if quickLookItemID != nil {
            quickLookItemID = nil
        } else {
            quickLookItemID = selectedItem?.id
        }
    }

    public func openQuickLook(for item: ClipboardItem) {
        selectedItemID = item.id
        quickLookItemID = (quickLookItemID == item.id) ? nil : item.id
    }

    public func closeQuickLook() {
        quickLookItemID = nil
    }

    public func moveSelection(delta: Int) {
        let list = filteredItems
        guard !list.isEmpty else {
            selectedItemID = nil
            return
        }
        guard let currentID = selectedItemID,
              let currentIndex = list.firstIndex(where: { $0.id == currentID }) else {
            selectedItemID = list.first?.id
            return
        }
        let nextIndex = max(0, min(list.count - 1, currentIndex + delta))
        selectedItemID = list[nextIndex].id
        if quickLookItemID != nil {
            quickLookItemID = list[nextIndex].id
        }
    }

    public func cycleFilter() {
        let all = ClipboardFilter.allCases
        guard let idx = all.firstIndex(of: selectedFilter) else { return }
        selectedFilter = all[(idx + 1) % all.count]
    }

    public func pasteItem(atIndex index: Int, plainTextOnly: Bool = false) {
        let list = filteredItems
        guard index >= 0 && index < list.count else { return }
        paste(item: list[index], plainTextOnly: plainTextOnly)
    }

    public func pasteSelected(plainTextOnly: Bool = false) {
        guard let item = selectedItem else { return }
        paste(item: item, plainTextOnly: plainTextOnly)
    }

    public func paste(item: ClipboardItem, plainTextOnly: Bool = false) {
        onWillPaste?()
        selectedItemID = item.id
        quickLookItemID = nil
        if !isPanelPinned {
            onRequestClose?()
        }
        Task { @MainActor in
            let outcome = await clipboardService.paste(item: item, plainTextOnly: plainTextOnly)
            let symbol: String
            switch outcome {
            case .pasted: symbol = "checkmark.circle.fill"
            case .copiedOnly: symbol = "doc.on.clipboard.fill"
            case .failed: symbol = "exclamationmark.triangle.fill"
            }
            HUDToastPresenter.shared.show(outcome.toastMessage, symbolName: symbol)
        }
    }

    public func copyOnly(item: ClipboardItem, plainTextOnly: Bool = false) {
        let outcome = clipboardService.copyOnly(item: item, plainTextOnly: plainTextOnly)
        if !isPanelPinned {
            onRequestClose?()
        }
        HUDToastPresenter.shared.show(outcome.toastMessage, symbolName: "doc.on.clipboard.fill")
    }

    public func togglePinSelected() {
        guard let item = selectedItem else { return }
        clipboardService.togglePin(itemID: item.id)
    }

    public func togglePin(_ item: ClipboardItem) {
        clipboardService.togglePin(itemID: item.id)
    }

    public func deleteSelected() {
        guard let item = selectedItem else { return }
        delete(item)
    }

    public func delete(_ item: ClipboardItem) {
        let list = filteredItems
        let oldIndex = list.firstIndex(where: { $0.id == item.id }) ?? 0
        if quickLookItemID == item.id {
            quickLookItemID = nil
        }
        clipboardService.delete(itemID: item.id)
        let updated = filteredItems
        if !updated.isEmpty {
            let nextIdx = min(oldIndex, updated.count - 1)
            selectedItemID = updated[nextIdx].id
        } else {
            selectedItemID = nil
        }
    }

    public func editSelectedImage() {
        guard let item = selectedItem, item.kind == .image else { return }
        editImage(item)
    }

    public func editImage(_ item: ClipboardItem) {
        guard item.kind == .image,
              let image = clipboardService.loadFullImage(for: item) ?? clipboardService.loadThumbnail(for: item) else {
            HUDToastPresenter.shared.show("无法加载原图", symbolName: "exclamationmark.triangle.fill")
            return
        }
        quickLookItemID = nil
        onRequestClose?()
        onRequestEditImage?(item, image)
    }

    public func triggerCapture() {
        quickLookItemID = nil
        onRequestClose?()
        onRequestCapture?()
    }

    public func openSettings() {
        quickLookItemID = nil
        onRequestClose?()
        onRequestSettings?()
    }

    public func closePanel() {
        quickLookItemID = nil
        onRequestClose?()
    }

    // MARK: - Single-Pass O(N) Derived State Caching

    private func rebuildCounts() {
        var textCount = 0
        var imageCount = 0
        var pinnedCount = 0
        for item in items {
            if item.kind == .text { textCount += 1 }
            else if item.kind == .image { imageCount += 1 }
            if item.isPinned { pinnedCount += 1 }
        }
        cachedCounts = [
            .all: items.count,
            .text: textCount,
            .image: imageCount,
            .pinned: pinnedCount
        ]
    }

    private func rebuildFilteredItems() {
        let matched = items.filter { $0.matches(query: searchQuery, filter: selectedFilter) }
        filteredItems = matched.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned {
                return lhs.isPinned && !rhs.isPinned
            }
            return lhs.createdAt > rhs.createdAt
        }
        reconcileSelection()
    }

    private func reconcileSelection() {
        let list = filteredItems
        guard !list.isEmpty else {
            selectedItemID = nil
            quickLookItemID = nil
            return
        }
        if let current = selectedItemID, list.contains(where: { $0.id == current }) {
            return
        }
        selectedItemID = list.first?.id
    }
}
