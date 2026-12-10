import AppKit
import SwiftUI

/// Ultra-compact, one-click visual clipboard feed (404 × 590 pt):
/// - Click any card to paste/copy immediately (zero extra confirmation steps)
/// - Full-width readable screenshot cards + 2-column visual wall in Image tab
/// - Hover floating quick actions (Annotate, QuickLook, Pin, Delete)
/// - Inline QuickLook drawer (Spacebar or eye icon) for inspecting full text or HD image
public struct ClipboardPanelView: View {
    @ObservedObject public var viewModel: ClipboardPanelViewModel
    @FocusState private var isSearchFocused: Bool

    public init(viewModel: ClipboardPanelViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        ZStack {
            VStack(spacing: 0) {
                headerArea
                Divider().opacity(0.45)
                contentFeed
                Divider().opacity(0.45)
                compactFooter
            }

            // Instant Spacebar / Eye-icon QuickLook Lightbox overlay
            if let qlItem = viewModel.quickLookItem {
                QuickLookOverlayView(
                    item: qlItem,
                    fullImage: qlItem.kind == .image ? (viewModel.fullImage(for: qlItem) ?? viewModel.thumbnail(for: qlItem)) : nil,
                    onClose: { viewModel.closeQuickLook() },
                    onPaste: { viewModel.paste(item: qlItem) },
                    onEditImage: qlItem.kind == .image ? { viewModel.editImage(qlItem) } : nil
                )
                .transition(.opacity.combined(with: .scale(scale: 0.97)))
            }
        }
        .frame(width: 404, height: 590)
        .background(VisualEffectBackground(material: .hudWindow, blendingMode: .behindWindow))
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.15), lineWidth: 0.75)
        )
        .animation(.spring(response: 0.18, dampingFraction: 0.88), value: viewModel.quickLookItemID)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                isSearchFocused = true
            }
        }
    }

    // MARK: - Top Header (Search + Instant Capture + Pin + Tabs)

    private var headerArea: some View {
        VStack(spacing: 8) {
            HStack(spacing: 7) {
                // Search capsule
                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)

                    TextField("搜索历史文字、截图、应用…", text: $viewModel.searchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13.5))
                        .focused($isSearchFocused)

                    if !viewModel.searchQuery.isEmpty {
                        Button {
                            viewModel.searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                        .fill(Color.primary.opacity(0.065))
                )

                // Primary 1-click Screenshot & In-Place Annotate button
                Button {
                    viewModel.triggerCapture()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "scissors")
                            .font(.system(size: 12, weight: .bold))
                        Text("截图")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.accentColor)
                    )
                }
                .buttonStyle(.plain)
                .help("区域截图并原地标注 (⌥A)")

                // Keep Panel Pinned On Top toggle
                Button {
                    viewModel.isPanelPinned.toggle()
                    HUDToastPresenter.shared.show(
                        viewModel.isPanelPinned ? "已固定浮窗（点击外部不隐藏）" : "已恢复自动隐藏",
                        symbolName: viewModel.isPanelPinned ? "pin.fill" : "pin.slash"
                    )
                } label: {
                    Image(systemName: viewModel.isPanelPinned ? "pin.fill" : "pin")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(viewModel.isPanelPinned ? Color.orange : Color.secondary)
                        .frame(width: 28, height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(viewModel.isPanelPinned ? Color.orange.opacity(0.16) : Color.primary.opacity(0.055))
                        )
                }
                .buttonStyle(.plain)
                .help(viewModel.isPanelPinned ? "取消固定浮窗" : "固定浮窗在最前")

                // Settings
                Button {
                    viewModel.openSettings()
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color.primary.opacity(0.055))
                        )
                }
                .buttonStyle(.plain)
                .help("偏好设置 (⌘,)")
            }

            // Segmented Filter Pills
            HStack(spacing: 5) {
                ForEach(ClipboardFilter.allCases) { filter in
                    CompactFilterTab(
                        filter: filter,
                        count: viewModel.count(for: filter),
                        isSelected: viewModel.selectedFilter == filter
                    ) {
                        withAnimation(.spring(response: 0.16, dampingFraction: 0.86)) {
                            viewModel.selectedFilter = filter
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 11)
        .padding(.bottom, 9)
    }

    // MARK: - Visual Content Feed (Smart Single Column OR 2-Column Image Wall)

    private var contentFeed: some View {
        let items = viewModel.filteredItems
        return Group {
            if items.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: viewModel.searchQuery.isEmpty ? "doc.on.clipboard" : "magnifyingglass")
                        .font(.system(size: 30, weight: .ultraLight))
                        .foregroundStyle(.tertiary)
                    Text(viewModel.searchQuery.isEmpty ? "暂无剪贴板记录" : "没有找到匹配记录")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text(viewModel.searchQuery.isEmpty ? "平时按 ⌘C 复制或点右上角「截图」，都会自动留存在这里" : "试试切换分类或更换关键词")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.tertiary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 36)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if viewModel.selectedFilter == .image {
                // Dedicated 2-Column Visual Screenshot Wall
                ScrollViewReader { proxy in
                    ScrollView(.vertical, showsIndicators: true) {
                        LazyVGrid(
                            columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                            spacing: 10
                        ) {
                            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                                ImageGridCard(
                                    item: item,
                                    index: index,
                                    isSelected: viewModel.selectedItem?.id == item.id,
                                    thumbnail: viewModel.thumbnail(for: item),
                                    onPaste: { viewModel.paste(item: item) },
                                    onAnnotate: { viewModel.editImage(item) },
                                    onQuickLook: { viewModel.openQuickLook(for: item) },
                                    onTogglePin: { viewModel.togglePin(item) },
                                    onDelete: { viewModel.delete(item) }
                                )
                                .id(item.id)
                            }
                        }
                        .padding(12)
                    }
                    .onChange(of: viewModel.selectedItemID) { _, newID in
                        if let newID {
                            withAnimation(.easeOut(duration: 0.12)) {
                                proxy.scrollTo(newID, anchor: .center)
                            }
                        }
                    }
                }
            } else {
                // Unified Sleek Vertical Card Stream
                ScrollViewReader { proxy in
                    ScrollView(.vertical, showsIndicators: true) {
                        LazyVStack(spacing: 8) {
                            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                                FeedClipboardCard(
                                    item: item,
                                    index: index,
                                    referenceNow: viewModel.presentationTimestamp,
                                    isSelected: viewModel.selectedItem?.id == item.id,
                                    imagePreview: item.kind == .image ? viewModel.thumbnail(for: item) : nil,
                                    onClickPaste: { viewModel.paste(item: item) },
                                    onPlainTextPaste: { viewModel.paste(item: item, plainTextOnly: true) },
                                    onAnnotate: { viewModel.editImage(item) },
                                    onQuickLook: { viewModel.openQuickLook(for: item) },
                                    onTogglePin: { viewModel.togglePin(item) },
                                    onDelete: { viewModel.delete(item) }
                                )
                                .id(item.id)
                            }
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 10)
                    }
                    .onChange(of: viewModel.selectedItemID) { _, newID in
                        if let newID {
                            withAnimation(.easeOut(duration: 0.12)) {
                                proxy.scrollTo(newID, anchor: .center)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Minimal Footer

    private var compactFooter: some View {
        HStack(spacing: 10) {
            hint(key: "单击/↵", label: "直接粘贴")
            hint(key: "Space", label: "预览")
            if viewModel.selectedItem?.kind == .image {
                hint(key: "E", label: "标注", emphasized: true)
            }
            Spacer()
            Button {
                viewModel.closePanel()
            } label: {
                HStack(spacing: 3) {
                    KeycapBadge("Esc")
                    Text("关闭")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .frame(height: 30)
        .background(Color.primary.opacity(0.025))
    }

    private func hint(key: String, label: String, emphasized: Bool = false) -> some View {
        HStack(spacing: 3.5) {
            KeycapBadge(key, emphasized: emphasized)
            Text(label)
                .font(.system(size: 10.5))
                .foregroundStyle(emphasized ? Color.accentColor : Color.secondary)
        }
    }
}

// MARK: - Filter Pill Tab

private struct CompactFilterTab: View {
    let filter: ClipboardFilter
    let count: Int
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: filter.sfSymbolName)
                    .font(.system(size: 10.5, weight: .semibold))
                Text(filter.rawValue)
                    .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                if count > 0 {
                    Text("\(count)")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .opacity(0.75)
                }
            }
            .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.15) : Color.primary.opacity(0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                    .strokeBorder(isSelected ? Color.accentColor.opacity(0.32) : Color.clear, lineWidth: 0.75)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Unified One-Click Feed Card (Generous Image Card + Clean Text Card)

private struct FeedClipboardCard: View {
    let item: ClipboardItem
    let index: Int
    let referenceNow: Date
    let isSelected: Bool
    let imagePreview: NSImage?
    let onClickPaste: () -> Void
    let onPlainTextPaste: () -> Void
    let onAnnotate: () -> Void
    let onQuickLook: () -> Void
    let onTogglePin: () -> Void
    let onDelete: () -> Void

    private static let imageHeight: CGFloat = 146
    @State private var isHovered = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Button(action: onClickPaste) { cardContent }
                .buttonStyle(.plain)
                .help("单击粘贴到原窗口")

            if item.kind == .image {
                Button(action: onAnnotate) {
                    HStack(spacing: 4) {
                        Image(systemName: "pencil.tip")
                            .font(.system(size: 10.5, weight: .bold))
                        Text("标注编辑")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.accentColor))
                    .shadow(color: Color.black.opacity(0.28), radius: 4, y: 1)
                }
                .buttonStyle(.plain)
                .padding(.bottom, 7)
                .frame(height: Self.imageHeight, alignment: .bottom)
                .padding(.top, 10)
                .padding(.trailing, 17)
            }

            // Floating Hover Quick-Actions Capsule
            if isHovered {
                HStack(spacing: 3) {
                    quickIcon("eye", help: "预览全部 (Space)", action: onQuickLook)
                    if item.kind == .text {
                        quickIcon("textformat", help: "纯文本粘贴 (⇧↵)", action: onPlainTextPaste)
                    }
                    quickIcon(
                        item.isPinned ? "pin.slash" : "pin",
                        tint: item.isPinned ? .orange : .primary,
                        help: item.isPinned ? "取消置顶" : "置顶 (⌘P)",
                        action: onTogglePin
                    )
                    quickIcon("trash", tint: .red, help: "删除 (⌘⌫)", action: onDelete)
                }
                .padding(4)
                .background(
                    VisualEffectBackground(material: .popover, blendingMode: .withinWindow)
                        .clipShape(Capsule())
                )
                .overlay(
                    Capsule().strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.6)
                )
                .shadow(color: Color.black.opacity(0.16), radius: 5, y: 2)
                .padding(7)
                .transition(.opacity.combined(with: .scale(scale: 0.94)))
            }
        }
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isHovered = hovering
            }
        }
    }

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 7) {
            // Card Primary Content
            switch item.kind {
            case .image:
                ZStack(alignment: .bottomLeading) {
                    CheckerboardBackdrop(squareSize: 9)
                    if let imagePreview {
                        Image(nsImage: imagePreview)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(maxWidth: .infinity, maxHeight: Self.imageHeight)
                            .clipped()
                    } else {
                        Image(systemName: "photo")
                            .font(.system(size: 24))
                            .foregroundStyle(.secondary)
                    }

                    if let res = item.resolutionLabel {
                        Text(res)
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2.5)
                            .background(Capsule().fill(Color.black.opacity(0.58)))
                            .padding(7)
                    }
                }
                .frame(height: Self.imageHeight)
                .clipShape(RoundedRectangle(cornerRadius: 8.5, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.5)
                )

            case .text:
                Text(item.textContent ?? "")
                    .font(item.isCodeLike
                          ? .system(size: 11.5, design: .monospaced)
                          : .system(size: 13))
                    .foregroundStyle(.primary)
                    .lineLimit(item.isCodeLike ? 4 : 3)
                    .lineSpacing(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(item.isCodeLike ? 8 : 0)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(item.isCodeLike ? Color.primary.opacity(0.055) : Color.clear)
                    )

            case .file:
                HStack(spacing: 9) {
                    Image(systemName: "doc.on.doc.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(Color.accentColor)
                        .frame(width: 32, height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(Color.accentColor.opacity(0.12))
                        )
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.previewTitle)
                            .font(.system(size: 12.5, weight: .semibold))
                            .lineLimit(1)
                        if let firstPath = item.filePaths?.first {
                            Text(firstPath)
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    }
                    Spacer()
                }
            }

            // Compact Metadata Footer
            HStack(spacing: 6) {
                if item.isPinned {
                    HStack(spacing: 2) {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 9))
                        Text("置顶")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(Color.orange)
                    .padding(.horizontal, 5.5)
                    .padding(.vertical, 1.5)
                    .background(Capsule().fill(Color.orange.opacity(0.14)))
                }

                Text(item.sourceAppName ?? "剪贴板")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Text("·")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)

                Text(item.relativeTimeLabel(now: referenceNow))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)

                if item.kind == .text {
                    Text("· \(item.characterCount)字")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.tertiary)
                } else if let sz = item.formattedByteSize {
                    Text("· \(sz)")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.tertiary)
                }

                Spacer()

                if index < 9 && !isHovered {
                    KeycapBadge("⌘\(index + 1)")
                }
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(isSelected
                      ? Color.accentColor.opacity(0.12)
                      : (isHovered ? Color.primary.opacity(0.065) : Color.primary.opacity(0.038)))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(
                    isSelected ? Color.accentColor.opacity(0.55) : Color.primary.opacity(0.08),
                    lineWidth: isSelected ? 1.2 : 0.6
                )
        )
        .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    private func quickIcon(_ symbol: String, tint: Color = .primary, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 24, height: 22)
                .background(Circle().fill(Color.primary.opacity(0.06)))
        }
        .buttonStyle(.plain)
        .help(help)
    }
}

// MARK: - 2-Column Visual Screenshot Grid Card

private struct ImageGridCard: View {
    let item: ClipboardItem
    let index: Int
    let isSelected: Bool
    let thumbnail: NSImage?
    let onPaste: () -> Void
    let onAnnotate: () -> Void
    let onQuickLook: () -> Void
    let onTogglePin: () -> Void
    let onDelete: () -> Void

    @State private var isHovered = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Button(action: onPaste) { cardContent }
                .buttonStyle(.plain)
                .help("单击粘贴到原窗口")

            if isHovered {
                hoverActions
                    .padding(13)
            }
        }
        .onHover { isHovered = $0 }
        .contextMenu {
            Button("直接粘贴", action: onPaste)
            Button("标注编辑", action: onAnnotate)
            Button("大图预览", action: onQuickLook)
            Button(item.isPinned ? "取消置顶" : "置顶", action: onTogglePin)
            Divider()
            Button("删除", role: .destructive, action: onDelete)
        }
    }

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                CheckerboardBackdrop(squareSize: 8)
                if let thumbnail {
                    Image(nsImage: thumbnail)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(maxWidth: .infinity, maxHeight: 116)
                        .clipped()
                }
            }
            .frame(height: 116)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            HStack(spacing: 4) {
                if item.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(.orange)
                }
                Text(item.resolutionLabel ?? "图片")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                if index < 9 {
                    KeycapBadge("⌘\(index + 1)")
                }
            }
        }
        .padding(7)
        .background(
            RoundedRectangle(cornerRadius: 10.5, style: .continuous)
                .fill(isSelected ? Color.accentColor.opacity(0.14) : Color.primary.opacity(0.045))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10.5, style: .continuous)
                .strokeBorder(isSelected ? Color.accentColor.opacity(0.55) : Color.primary.opacity(0.09), lineWidth: isSelected ? 1.2 : 0.6)
        )
        .contentShape(RoundedRectangle(cornerRadius: 10.5, style: .continuous))
    }

    private var hoverActions: some View {
        HStack(spacing: 4) {
            Button(action: onAnnotate) {
                Image(systemName: "pencil.tip")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(Color.accentColor))
            }
            .buttonStyle(.plain)
            .help("标注编辑")

            Button(action: onQuickLook) {
                Image(systemName: "eye")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(Color.black.opacity(0.65)))
            }
            .buttonStyle(.plain)
            .help("大图预览")

            Button(action: onDelete) {
                Image(systemName: "trash")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(Color.red.opacity(0.8)))
            }
            .buttonStyle(.plain)
            .help("删除")
        }
    }
}

// MARK: - Instant QuickLook Lightbox Overlay (Spacebar / Eye Button)

private struct QuickLookOverlayView: View {
    let item: ClipboardItem
    let fullImage: NSImage?
    let onClose: () -> Void
    let onPaste: () -> Void
    let onEditImage: (() -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(item.sourceAppName ?? "详情预览")
                    .font(.system(size: 12.5, weight: .semibold))
                Text("· \(item.relativeTimeLabel())")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Divider().opacity(0.5)

            Group {
                switch item.kind {
                case .image:
                    ZStack {
                        CheckerboardBackdrop(squareSize: 10)
                        if let fullImage {
                            Image(nsImage: fullImage)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .padding(12)
                        }
                    }
                case .text:
                    ScrollView {
                        Text(item.textContent ?? "")
                            .font(item.isCodeLike ? .system(size: 12, design: .monospaced) : .system(size: 13.5))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                    }
                case .file:
                    ScrollView {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(item.filePaths ?? [], id: \.self) { path in
                                Text(path)
                                    .font(.system(size: 11.5, design: .monospaced))
                                    .textSelection(.enabled)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider().opacity(0.5)

            HStack(spacing: 8) {
                if let onEditImage {
                    Button(action: onEditImage) {
                        HStack(spacing: 5) {
                            Image(systemName: "pencil.tip.crop.circle")
                            Text("标注编辑")
                                .font(.system(size: 12.5, weight: .semibold))
                        }
                        .foregroundStyle(Color.accentColor)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.accentColor.opacity(0.14)))
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
                Button(action: onPaste) {
                    Text("立即粘贴 (↵)")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.accentColor))
                }
                .buttonStyle(.plain)
            }
            .padding(11)
        }
        .background(VisualEffectBackground(material: .popover, blendingMode: .withinWindow))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.18), lineWidth: 0.75)
        )
        .shadow(color: Color.black.opacity(0.32), radius: 18, y: 8)
        .padding(12)
        .background(Color.black.opacity(0.28).onTapGesture(perform: onClose))
    }
}
