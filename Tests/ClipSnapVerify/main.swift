import AppKit
import ClipSnapKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

private var passedCount = 0
private var failedCount = 0

private func check(_ condition: @autoclosure () -> Bool, _ message: String) {
    if condition() {
        passedCount += 1
        print("  [PASS] \(message)")
    } else {
        failedCount += 1
        fputs("  [FAIL] \(message)\n", stderr)
    }
}

@MainActor
private func verify() async {
    print("Running ClipSnap Verification Suite...")

    // 1. Clipboard item filtering & search
    let textItem = ClipboardItem(
        kind: .text,
        isPinned: true,
        sourceAppName: "Cursor",
        contentHash: "h1",
        textContent: "SELECT * FROM clipboard_items",
        isCodeLike: true
    )
    let imageItem = ClipboardItem(
        kind: .image,
        isPinned: false,
        sourceAppName: "Safari",
        contentHash: "h2",
        imageWidth: 1280,
        imageHeight: 720
    )
    check(textItem.matches(query: "clipboard", filter: .all), "Text keyword match")
    check(textItem.matches(query: "cursor", filter: .text), "Source app match in .text filter")
    check(textItem.matches(query: "", filter: .pinned), "Pinned item match")
    check(!textItem.matches(query: "", filter: .image), "Text excluded from .image filter")
    check(imageItem.matches(query: "1280", filter: .image), "Image resolution match")
    check(imageItem.matches(query: "截图", filter: .all), "Chinese screenshot keyword match")

    let hexItem = ClipboardItem(kind: .text, contentHash: "h3", textContent: " #4575F7 ")
    check(hexItem.detectedHexColor?.hexLabel == "#4575F7", "O(1) hex color swatch detection")
    let urlItem = ClipboardItem(kind: .text, contentHash: "h4", textContent: "https://developer.apple.com/macos/")
    check(urlItem.detectedURLHost == "developer.apple.com", "O(1) URL host detection")
    let sizedImage = ClipboardItem(kind: .image, contentHash: "h5", imageWidth: 960, imageHeight: 600, byteSize: 248_320)
    check(sizedImage.formattedByteSize == "243 KB" && sizedImage.compactResolutionLabel == "960 × 600",
          "Zero-allocation byte size and compact resolution formatting")

    // 2. ClipboardPanelViewModel sorting & keyboard navigation
    let mockClipboard = MockClipboardService()
    let mockSettings = MockSettingsStore()
    let vm = ClipboardPanelViewModel(clipboardService: mockClipboard, settingsStore: mockSettings)
    check(!vm.filteredItems.isEmpty, "Mock history populated")
    check(vm.filteredItems.first?.isPinned == true, "Pinned items sort first")
    let firstID = vm.selectedItem?.id
    vm.moveSelection(delta: 1)
    check(vm.selectedItem?.id != firstID, "Arrow key navigation moves selection")
    vm.cycleFilter()
    check(vm.selectedFilter == .text && vm.filteredItems.allSatisfy { $0.kind == .text }, "Tab cycles filter to .text")

    // 3. AnnotationDocument add / move / badge / crop / undo / redo
    let baseImage = NSImage(size: CGSize(width: 400, height: 300))
    let doc = AnnotationDocument(baseImage: baseImage)
    doc.addElement(AnnotationElement(shape: .arrow(start: CGPoint(x: 20, y: 20), end: CGPoint(x: 120, y: 80)), color: .redPreset, lineWidth: 4.5))
    doc.addElement(AnnotationElement(shape: .badge(center: CGPoint(x: 150, y: 120), number: doc.nextBadgeNumber), color: .bluePreset, lineWidth: 4.5))
    check(doc.elements.count == 2 && doc.nextBadgeNumber == 2, "Arrow & auto-increment badge added")

    doc.beginInteractiveMove()
    doc.translateSelected(by: CGSize(width: 15, height: -10))
    if case .badge(let center, _) = doc.elements[1].shape {
        check(abs(center.x - 165) < 0.01 && abs(center.y - 110) < 0.01, "Element translation accurate")
    } else {
        check(false, "Element translation shape preserved")
    }

    doc.undo()
    if case .badge(let center, _) = doc.elements[1].shape {
        check(abs(center.x - 150) < 0.01 && abs(center.y - 120) < 0.01, "Undo restores previous coordinates")
    } else {
        check(false, "Undo badge shape preserved")
    }

    doc.applyCrop(CGRect(x: 50, y: 50, width: 200, height: 150))
    check(doc.activeCanvasSize == CGSize(width: 200, height: 150), "Crop updates canvas size")
    doc.undo()
    check(doc.activeCanvasSize == CGSize(width: 400, height: 300), "Undo restores original canvas size")
    doc.redo()
    check(doc.activeCanvasSize == CGSize(width: 200, height: 150), "Redo re-applies crop")

    // 4. AnnotationRenderer full composite & PNG export
    let source = NSImage(size: CGSize(width: 320, height: 240))
    source.lockFocus()
    NSColor.systemBlue.setFill()
    CGRect(x: 0, y: 0, width: 320, height: 240).fill()
    source.unlockFocus()

    let renderDoc = AnnotationDocument(baseImage: source)
    renderDoc.addElement(AnnotationElement(shape: .rectangle(rect: CGRect(x: 20, y: 20, width: 100, height: 60)), color: .redPreset, lineWidth: 4))
    renderDoc.addElement(AnnotationElement(shape: .symbol(center: CGPoint(x: 160, y: 120), glyph: "✓", fontSize: 28), color: .greenPreset, lineWidth: 4))
    renderDoc.addElement(AnnotationElement(shape: .text(origin: CGPoint(x: 40, y: 150), content: "重点", fontSize: 18, hasBackdrop: true), color: .whitePreset, lineWidth: 4))
    renderDoc.addElement(AnnotationElement(shape: .mosaic(rect: CGRect(x: 180, y: 40, width: 80, height: 40), style: .pixelate, intensity: 12), color: .darkPreset, lineWidth: 4))
    renderDoc.applyCrop(CGRect(x: 10, y: 10, width: 200, height: 140))

    let rendered = AnnotationRenderer.renderFinalImage(from: renderDoc)
    check(abs(rendered.size.width - 200) < 0.5 && abs(rendered.size.height - 140) < 0.5, "Rendered image matches crop dimensions")

    let png = AnnotationRenderer.pngData(from: renderDoc)
    check(png != nil && (png?.count ?? 0) > 100, "Exported valid PNG data (\(png?.count ?? 0) bytes)")

    await verifyClipboardBackend()
    verifySettingsPersistence()

    print("Summary: \(passedCount) passed, \(failedCount) failed")
    exit(failedCount == 0 ? 0 : 1)
}

@MainActor
private func verifyClipboardBackend() async {
    print("Checking clipboard backend...")
    let directory = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
        .appendingPathComponent("ClipSnapVerify-\(UUID().uuidString)", isDirectory: true)
    let pasteboard = NSPasteboard.withUniqueName()
    defer {
        pasteboard.releaseGlobally()
        try? FileManager.default.removeItem(at: directory)
    }

    do {
        let store = try SQLiteClipboardStore(directory: directory)
        let settings = MockSettingsStore(initial: AppSettings(maxHistoryCount: 3))
        let backend = ClipboardService(
            settingsStore: settings, permissionService: MockPermissionService(), store: store, pasteboard: pasteboard
        )
        let initial = try store.items()
        check(initial.isEmpty, "New SQLite history is empty")

        func record(_ text: String) async {
            pasteboard.clearContents()
            pasteboard.setString(text, forType: .string)
            await backend.pollClipboard()
        }

        await record("first copied text")
        guard let first = backend.currentItems.first else {
            check(false, "SQLite stores the first copy")
            return
        }
        check(first.contentHash == "dfd0acaa22e3705a373af90a2d0f213c44284cbb8c825230bc19e621c1275478",
              "Clipboard content uses SHA-256")
        await record("second copied text")
        let second = backend.currentItems.first
        check(backend.currentItems.map(\.textContent) == ["second copied text", "first copied text"], "SQLite reads newest items first")

        await record("first copied text")
        check(backend.currentItems.count == 2 && backend.currentItems.first?.id == first.id &&
              (backend.currentItems.first?.createdAt ?? .distantPast) > first.createdAt,
              "A duplicate copy promotes its existing row and refreshes its timestamp")

        backend.togglePin(itemID: first.id)
        await record("first copied text")
        let reopened = try SQLiteClipboardStore(directory: directory).items()
        check(reopened.count == 2 && reopened.first?.id == first.id && reopened.first?.isPinned == true,
              "Reopening SQLite preserves history and updated pin state")

        guard let sample = backendSampleImage(), let tiff = NSBitmapImageRep(cgImage: sample).tiffRepresentation else {
            check(false, "Create a Retina image fixture")
            return
        }
        let image = NSImage(cgImage: sample, size: CGSize(width: 320, height: 190))
        pasteboard.clearContents()
        pasteboard.setData(tiff, forType: .tiff)
        await backend.pollClipboard()
        guard let imported = backend.currentItems.first(where: { $0.kind == .image }),
              let pngPath = imported.imageFilePath, let thumbPath = imported.thumbnailFilePath else {
            check(false, "A TIFF pasteboard image becomes a SQLite item with disk assets")
            return
        }
        let png = CGImageSourceCreateWithURL(URL(fileURLWithPath: pngPath) as CFURL, nil)
        let jpeg = CGImageSourceCreateWithURL(URL(fileURLWithPath: thumbPath) as CFURL, nil)
        let thumb = jpeg.flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) }
        check(png.flatMap(CGImageSourceGetType) as String? == UTType.png.identifier &&
              imported.imageWidth == 640 && imported.imageHeight == 380,
              "TIFF is normalized to full-resolution PNG")
        check(jpeg.flatMap(CGImageSourceGetType) as String? == UTType.jpeg.identifier &&
              thumb?.width == 320 && thumb?.height == 190 && backend.loadThumbnail(for: imported) != nil,
              "Thumbnail is a proportional JPEG with a maximum side of 320 px")

        pasteboard.clearContents()
        pasteboard.setData(tiff, forType: .tiff)
        await backend.pollClipboard()
        check(backend.currentItems.filter { $0.kind == .image }.map(\.id) == [imported.id],
              "Copying the same image bytes promotes the existing image")
        pasteboard.clearContents()
        pasteboard.setData(try Data(contentsOf: URL(fileURLWithPath: pngPath)), forType: .png)
        await backend.pollClipboard()
        check(backend.currentItems.filter { $0.kind == .image }.map(\.id) == [imported.id],
              "A stored PNG resolves to the same image as the original TIFF")

        let imageOutcome = await backend.paste(item: imported, plainTextOnly: false)
        let imageInput = NSTextView()
        imageInput.importsGraphics = true
        check(imageOutcome == .copiedOnly(reason: "未开启辅助功能") &&
              imageInput.readSelection(from: pasteboard) && imageInput.string.contains("\u{FFFC}"),
              "History image is immediately available to a native rich text input")

        let textOutcome = await backend.paste(item: first, plainTextOnly: false)
        let textInput = NSTextView()
        check(textOutcome == .copiedOnly(reason: "未开启辅助功能") &&
              textInput.readSelection(from: pasteboard) && textInput.string == first.textContent,
              "History text is immediately available to a native text input")

        settings.settings.maxHistoryCount = 2
        await record("third copied text")
        check(backend.currentItems.count == 3 && backend.currentItems.contains { $0.id == first.id && $0.isPinned } &&
              !backend.currentItems.contains { $0.id == second?.id },
              "The limit excludes pins and evicts the oldest unpinned entry")
        await record("fourth copied text")
        check(!backend.currentItems.contains { $0.id == imported.id } &&
              !FileManager.default.fileExists(atPath: pngPath) && !FileManager.default.fileExists(atPath: thumbPath),
              "Eviction removes both image assets")

        pasteboard.clearContents()
        pasteboard.setData(tiff, forType: .tiff)
        await backend.pollClipboard()
        if let restored = backend.currentItems.first(where: { $0.kind == .image }) {
            check(restored.id != imported.id && restored.contentHash == imported.contentHash &&
                  backend.loadFullImage(for: restored) != nil,
                  "A duplicate fingerprint can reimport content after eviction")
            backend.delete(itemID: restored.id)
        } else {
            check(false, "A duplicate fingerprint can reimport content after eviction")
        }

        let edited = await backend.saveEditedImage(image, sourceItemID: imported.id, autoPaste: false)
        guard let editedItem = edited.item, let editedPNG = editedItem.imageFilePath,
              let editedJPEG = editedItem.thumbnailFilePath else {
            check(false, "Edited images create new SQLite entries")
            return
        }
        check(editedItem.id != imported.id && editedItem.imageWidth == 640 && editedItem.imageHeight == 380 &&
              pasteboard.data(forType: .png) != nil && backend.loadFullImage(for: editedItem) != nil,
              "Edited image saves and copies at its Retina pixel dimensions")
        await backend.pollClipboard()
        check(backend.currentItems.first(where: { $0.id == editedItem.id })?.createdAt == editedItem.createdAt,
              "ClipSnap image writes do not trigger another import")
        backend.delete(itemID: editedItem.id)
        check(!backend.currentItems.contains { $0.id == editedItem.id } &&
              !FileManager.default.fileExists(atPath: editedPNG) && !FileManager.default.fileExists(atPath: editedJPEG),
              "Explicit deletion removes the SQLite row and both assets")

        let sameImage = await backend.saveEditedImage(image, sourceItemID: nil, autoPaste: false)
        let anotherImage = await backend.saveEditedImage(image, sourceItemID: nil, autoPaste: false)
        check(sameImage.item?.contentHash == anotherImage.item?.contentHash &&
              sameImage.item?.id != anotherImage.item?.id,
              "An explicit image save creates a new entry even for identical content")
        settings.settings.maxHistoryCount = 1
        let oldestImagePath = sameImage.item?.imageFilePath ?? ""
        check(backend.currentItems.map(\.id) == [first.id, anotherImage.item?.id] &&
              !FileManager.default.fileExists(atPath: oldestImagePath),
              "Reducing the history limit evicts unpinned images immediately")

        settings.settings.maxHistoryCount = 3
        let markers = [
            "org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType",
            "org.nspasteboard.AutoGeneratedType", "com.agilebits.onepassword"
        ]
        let historyBeforeSensitiveCopy = backend.currentItems
        for marker in markers {
            pasteboard.clearContents()
            let secret = NSPasteboardItem()
            secret.setString("sensitive value", forType: .string)
            let flag = NSPasteboardItem()
            flag.setData(Data(), forType: NSPasteboard.PasteboardType(marker))
            pasteboard.writeObjects([secret, flag])
            await backend.pollClipboard()
            check(backend.currentItems == historyBeforeSensitiveCopy, "Sensitive type is filtered (\(marker))")
        }
        settings.settings.ignoreConcealedContent = false
        let allowed = NSPasteboardItem()
        allowed.setString("privacy preference fixture", forType: .string)
        allowed.setData(Data(), forType: NSPasteboard.PasteboardType(markers[0]))
        pasteboard.clearContents()
        pasteboard.writeObjects([allowed])
        await backend.pollClipboard()
        check(backend.currentItems.contains { $0.textContent == "privacy preference fixture" },
              "Sensitive filtering honors the saved preference")

        let html = Data("<p>你好 &amp; <b>world</b><br>next line</p><script>hidden</script>".utf8)
        pasteboard.clearContents()
        pasteboard.setData(html, forType: .html)
        await backend.pollClipboard()
        if let text = backend.currentItems.first(where: { $0.textContent == "你好 & world\nnext line" }) {
            let outcome = await backend.paste(item: text, plainTextOnly: false)
            check(outcome == .copiedOnly(reason: "未开启辅助功能") && pasteboard.data(forType: .html) == html,
                  "HTML yields a plain summary and preserves rich paste when accessibility is denied")
            let plainOutcome = backend.copyOnly(item: text, plainTextOnly: true)
            check(plainOutcome == .copiedOnly(reason: nil) && pasteboard.string(forType: .string) == text.textContent &&
                  !(pasteboard.types ?? []).contains(.html), "Plain-text copy strips rich formatting")
        } else {
            check(false, "HTML yields a Unicode plain-text summary")
        }

        let rtf = Data("{\\rtf1\\ansi Rich \\b clipboard\\b0 }".utf8)
        pasteboard.clearContents()
        pasteboard.setData(rtf, forType: .rtf)
        await backend.pollClipboard()
        check(backend.currentItems.contains { $0.textContent == "Rich clipboard" }, "RTF yields a plain-text summary")

        let paths = [directory.appendingPathComponent("one").path, directory.appendingPathComponent("two").path]
        for path in paths { try Data().write(to: URL(fileURLWithPath: path)) }
        pasteboard.clearContents()
        pasteboard.writeObjects(paths.map { URL(fileURLWithPath: $0) as NSURL })
        await backend.pollClipboard()
        check(backend.currentItems.contains { $0.kind == .file && $0.filePaths == paths }, "Multiple file URLs are preserved")

        backend.clearUnpinnedHistory()
        check(backend.currentItems.map(\.id) == [first.id], "Clearing unpinned history retains pinned history")

        await record("before another connection writes")
        if let prior = backend.currentItems.first(where: { !$0.isPinned }) {
            let peer = ClipboardService(
                settingsStore: settings, permissionService: MockPermissionService(),
                store: try SQLiteClipboardStore(directory: directory), pasteboard: pasteboard
            )
            peer.delete(itemID: prior.id)
            pasteboard.clearContents()
            pasteboard.setString("after another connection writes", forType: .string)
            await peer.pollClipboard()
            let refreshed = try store.items()
            check(refreshed.contains { $0.textContent == "after another connection writes" } &&
                  !refreshed.contains { $0.id == prior.id },
                  "A second SQLite connection invalidates cached metadata")
        } else {
            check(false, "A second SQLite connection invalidates cached metadata")
        }

        backend.startMonitoring()
        defer { backend.stopMonitoring() }
        pasteboard.clearContents()
        pasteboard.setString("timer fixture", forType: .string)
        let deadline = ContinuousClock.now + .seconds(2)
        while ContinuousClock.now < deadline && !backend.currentItems.contains(where: { $0.textContent == "timer fixture" }) {
            try await Task.sleep(for: .milliseconds(50))
        }
        check(backend.currentItems.contains { $0.textContent == "timer fixture" }, "The live run-loop timer imports external writes")
    } catch {
        check(false, "Clipboard backend verification error: \(error)")
    }
}

private func backendSampleImage() -> CGImage? {
    guard let context = CGContext(
        data: nil, width: 640, height: 380, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }
    context.setFillColor(red: 0.1, green: 0.35, blue: 0.8, alpha: 0.8)
    context.fill(CGRect(x: 20, y: 20, width: 600, height: 340))
    return context.makeImage()
}

@MainActor
private func verifySettingsPersistence() {
    let suite = "ClipSnapVerify.\(UUID().uuidString)"
    guard let defaults = UserDefaults(suiteName: suite) else {
        check(false, "Create an isolated UserDefaults suite")
        return
    }
    defer { defaults.removePersistentDomain(forName: suite) }

    let settings = SettingsStore(defaults: defaults)
    settings.settings = AppSettings(launchAtLogin: true, maxHistoryCount: 100, historyShortcut: .altHistoryShiftCmdV)
    let reopened = SettingsStore(defaults: defaults)
    check(reopened.settings == settings.settings, "Settings persist across instances, including login preference in a CLI")
    reopened.resetToDefaults()
    check(SettingsStore(defaults: defaults).settings == AppSettings(), "Reset persists default settings")
}

await verify()
