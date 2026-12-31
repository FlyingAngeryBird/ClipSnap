import AppKit
import SwiftUI

/// Sculpted Luminous Atelier Floating Clipboard HUD (418 × 612 pt):
/// - Zero-shadow single-pass card surfaces for locked 120Hz scrolling
/// - Real macOS source-app icons, O(1) smart color/URL/code enrichment, sliding segmented filter rail
/// - Click any card to paste immediately; non-overlapping top-right hover action bar
public struct ClipboardPanelView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject public var viewModel: ClipboardPanelViewModel
    @FocusState private var isSearchFocused: Bool
    @Namespace private var filterRailNamespace

    public init(viewModel: ClipboardPanelViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        let accent = ClipSnapTheme.accent(for: colorScheme)

        ZStack {
            VStack(spacing: 0) {
                headerArea(accent: accent)
                subtleHairline
                contentFeed
                subtleHairline
                compactFooter(accent: accent)
            }

            if let qlItem = viewModel.quickLookItem {
                QuickLookOverlayView(
                    item: qlItem,
                    fullImage: qlItem.kind == .image ? (viewModel.fullImage(for: qlItem) ?? viewModel.thumbnail(for: qlItem)) : nil,
                    onClose: { viewModel.closeQuickLook() },
                    onPaste: { viewModel.paste(item: qlItem) },
                    onPlainTextPaste: qlItem.kind != .image ? { viewModel.paste(item: qlItem, plainTextOnly: true) } : nil,
                    onEditImage: qlItem.kind == .image ? { viewModel.editImage(qlItem) } : nil
                )
                .transition(.opacity.combined(with: .scale(scale: 0.975)))
            }
        }
        .frame(width: 418, height: 612)
        .background(panelBackdrop(accent: accent))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(ClipSnapTheme.panelRimGradient(for: colorScheme), lineWidth: 1)
        )
        .animation(.spring(response: 0.18, dampingFraction: 0.88), value: viewModel.quickLookItemID)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                isSearchFocused = true
            }
        }
    }

    private func panelBackdrop(accent: Color) -> some View {
        ZStack(alignment: .top) {
            VisualEffectBackground(material: .popover, blendingMode: .behindWindow)
            ClipSnapTheme.windowVeil(for: colorScheme)
            LinearGradient(
                colors: [
                    accent.opacity(colorScheme == .dark ? 0.085 : 0.05),
                    Color.clear
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 112)
        }
    }

    private var subtleHairline: some View {
        Rectangle()
            .fill(
                colorScheme == .dark
                    ? Color.white.opacity(0.075)
                    : Color.black.opacity(0.065)
            )
            .frame(height: 0.75)
            .padding(.horizontal, 14)
    }

    // MARK: - Top Sculpted Header

    private func headerArea(accent: Color) -> some View {
        VStack(spacing: 9) {
            HStack(spacing: 7) {
                // Luminous Search Capsule
                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(
                            (isSearchFocused || !viewModel.searchQuery.isEmpty)
                                ? accent
                                : Color.secondary.opacity(0.85)
                        )

                    TextField("搜索文字、代码、截图或来源…", text: $viewModel.searchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .focused($isSearchFocused)

                    if !viewModel.searchQuery.isEmpty {
                        Button {
                            viewModel.searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("清空搜索 (Esc)")
                    }
                }
                .padding(.horizontal, 10)
                .frame(height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(
                            colorScheme == .dark
                                ? Color.white.opacity(isSearchFocused ? 0.085 : 0.055)
                                : Color.white.opacity(isSearchFocused ? 0.92 : 0.72)
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(
                            isSearchFocused
                                ? accent.opacity(0.55)
                                : (colorScheme == .dark ? Color.white.opacity(0.11) : Color.black.opacity(0.08)),
                            lineWidth: isSearchFocused ? 1.1 : 0.75
                        )
                )

                // Signature Jewel Screenshot CTA
                CaptureActionPill(action: { viewModel.triggerCapture() })

                // Keep Panel Pinned Toggle
                HeaderIconButton(
                    symbol: viewModel.isPanelPinned ? "pin.fill" : "pin",
                    isActive: viewModel.isPanelPinned,
                    activeColor: ClipSnapTheme.pinAmber,
                    help: viewModel.isPanelPinned ? "取消固定浮窗" : "固定浮窗在最前（点击外部不隐藏）"
                ) {
                    viewModel.isPanelPinned.toggle()
                    HUDToastPresenter.shared.show(
                        viewModel.isPanelPinned ? "已固定浮窗（点击外部不自动收起）" : "已恢复自动收起",
                        symbolName: viewModel.isPanelPinned ? "pin.fill" : "pin.slash"
                    )
                }

                // Preferences
                HeaderIconButton(
                    symbol: "slider.horizontal.3",
                    isActive: false,
                    activeColor: accent,
                    help: "偏好设置 (⌘,)"
                ) {
                    viewModel.openSettings()
                }
            }

            // Recessed Sliding Segmented Rail
            HStack(spacing: 3) {
                ForEach(ClipboardFilter.allCases) { filter in
                    SlidingFilterTab(
                        filter: filter,
                        count: viewModel.count(for: filter),
                        isSelected: viewModel.selectedFilter == filter,
                        namespace: filterRailNamespace
                    ) {
                        withAnimation(.spring(response: 0.20, dampingFraction: 0.86)) {
                            viewModel.selectedFilter = filter
                        }
                    }
                }
            }
            .padding(3)
            .background(
                RoundedRectangle(cornerRadius: 10.5, style: .continuous)
                    .fill(ClipSnapTheme.recessedTrackFill(for: colorScheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10.5, style: .continuous)
                    .strokeBorder(
                        colorScheme == .dark ? Color.white.opacity(0.07) : Color.black.opacity(0.05),
                        lineWidth: 0.6
                    )
            )
        }
        .padding(.horizontal, 13)
        .padding(.top, 12)
        .padding(.bottom, 10)
    }

    // MARK: - Content Feed

    private var contentFeed: some View {
        let items = viewModel.filteredItems
        return Group {
            if items.isEmpty {
                EmptyClipboardStateView(isSearching: !viewModel.searchQuery.isEmpty)
            } else if viewModel.selectedFilter == .image {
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
                                    onCopyOnly: { viewModel.copyOnly(item: item) },
                                    onAnnotate: { viewModel.editImage(item) },
                                    onQuickLook: { viewModel.openQuickLook(for: item) },
                                    onTogglePin: { viewModel.togglePin(item) },
                                    onDelete: { viewModel.delete(item) }
                                )
                                .id(item.id)
                            }
                        }
                        .padding(.horizontal, 13)
                        .padding(.vertical, 11)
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
                                    onCopyOnly: { viewModel.copyOnly(item: item) },
                                    onPlainTextPaste: { viewModel.paste(item: item, plainTextOnly: true) },
                                    onAnnotate: { viewModel.editImage(item) },
                                    onQuickLook: { viewModel.openQuickLook(for: item) },
                                    onTogglePin: { viewModel.togglePin(item) },
                                    onDelete: { viewModel.delete(item) }
                                )
                                .id(item.id)
                            }
                        }
                        .padding(.horizontal, 13)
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

    // MARK: - Whisper-Quiet Sculpted Footer

    private func compactFooter(accent: Color) -> some View {
        HStack(spacing: 10) {
            footerHint(key: "单击/↵", label: "粘贴")
            footerHint(key: "Space", label: "预览")
            footerHint(key: "Tab", label: "分类")
            if viewModel.selectedItem?.kind == .image {
                footerHint(key: "E", label: "标注", emphasized: true, accent: accent)
            }

            Spacer()

            Text("\(viewModel.filteredItems.count) 条")
                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                .foregroundStyle(.tertiary)

            Button {
                viewModel.closePanel()
            } label: {
                KeycapBadge("Esc")
            }
            .buttonStyle(.plain)
            .help("关闭浮窗 (Esc)")
        }
        .padding(.horizontal, 14)
        .frame(height: 32)
    }

    private func footerHint(key: String, label: String, emphasized: Bool = false, accent: Color = .accentColor) -> some View {
        HStack(spacing: 3.5) {
            KeycapBadge(key, emphasized: emphasized)
            Text(label)
                .font(.system(size: 10.5, weight: emphasized ? .semibold : .regular))
                .foregroundStyle(emphasized ? accent : Color.secondary.opacity(0.88))
        }
    }
}

// MARK: - Header Controls & Sliding Segmented Tab

private struct CaptureActionPill: View {
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4.5) {
                Image(systemName: "viewfinder")
                    .font(.system(size: 12, weight: .bold))
                Text("截图")
                    .font(.system(size: 12, weight: .semibold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 11)
            .frame(height: 32)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(ClipSnapTheme.primaryPillGradient)
                    .brightness(isHovered ? 0.06 : 0)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.36), Color.white.opacity(0.08)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.75
                    )
            )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help("区域截图并原地标注 (⌥A)")
    }
}

private struct HeaderIconButton: View {
    @Environment(\.colorScheme) private var colorScheme
    let symbol: String
    let isActive: Bool
    let activeColor: Color
    let help: String
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12.5, weight: isActive ? .semibold : .medium))
                .foregroundStyle(isActive ? activeColor : (isHovered ? Color.primary : Color.secondary))
                .frame(width: 32, height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(backgroundColor)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(borderColor, lineWidth: 0.75)
                )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help(help)
    }

    private var backgroundColor: Color {
        if isActive {
            return activeColor.opacity(colorScheme == .dark ? 0.20 : 0.14)
        }
        if isHovered {
            return colorScheme == .dark ? Color.white.opacity(0.11) : Color.white.opacity(0.92)
        }
        return colorScheme == .dark ? Color.white.opacity(0.055) : Color.white.opacity(0.68)
    }

    private var borderColor: Color {
        if isActive {
            return activeColor.opacity(0.42)
        }
        return colorScheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.07)
    }
}

private struct SlidingFilterTab: View {
    @Environment(\.colorScheme) private var colorScheme
    let filter: ClipboardFilter
    let count: Int
    let isSelected: Bool
    let namespace: Namespace.ID
    let action: () -> Void

    var body: some View {
        let accent = ClipSnapTheme.accent(for: colorScheme)
        let tint = (filter == .pinned && isSelected) ? ClipSnapTheme.pinAmber : accent

        Button(action: action) {
            HStack(spacing: 4.5) {
                Image(systemName: filter.sfSymbolName)
                    .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? tint : Color.secondary.opacity(0.85))

                Text(filter.rawValue)
                    .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? Color.primary : Color.secondary)

                if count > 0 {
                    Text("\(count)")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(isSelected ? tint : Color.secondary.opacity(0.68))
                        .padding(.horizontal, 4.5)
                        .padding(.vertical, 0.5)
                        .background(
                            Capsule()
                                .fill(isSelected ? tint.opacity(0.14) : Color.clear)
                        )
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 5.5)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(
                            colorScheme == .dark
                                ? Color.white.opacity(0.13)
                                : Color.white.opacity(0.96)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(
                                    colorScheme == .dark
                                        ? Color.white.opacity(0.18)
                                        : Color.black.opacity(0.08),
                                    lineWidth: 0.6
                                )
                        )
                        .matchedGeometryEffect(id: "activeFilterPill", in: namespace)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Empty State View

private struct EmptyClipboardStateView: View {
    @Environment(\.colorScheme) private var colorScheme
    let isSearching: Bool

    var body: some View {
        let accent = ClipSnapTheme.accent(for: colorScheme)
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(accent.opacity(colorScheme == .dark ? 0.14 : 0.09))
                    .frame(width: 56, height: 56)
                Circle()
                    .strokeBorder(accent.opacity(0.24), lineWidth: 0.75)
                    .frame(width: 56, height: 56)
                Image(systemName: isSearching ? "magnifyingglass" : "sparkles.rectangle.stack")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(accent)
            }

            VStack(spacing: 5) {
                Text(isSearching ? "没有匹配的剪贴记录" : "剪贴板静候佳音")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(.primary)

                if isSearching {
                    Text("试试切换上方分类标签，或输入更简短的关键词")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                } else {
                    HStack(spacing: 4) {
                        Text("按")
                        KeycapBadge("⌘C")
                        Text("复制内容或按")
                        KeycapBadge("⌥A", emphasized: true)
                        Text("框选截图")
                    }
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Editorial One-Click Feed Card

private struct FeedClipboardCard: View {
    @Environment(\.colorScheme) private var colorScheme
    let item: ClipboardItem
    let index: Int
    let referenceNow: Date
    let isSelected: Bool
    let imagePreview: NSImage?
    let onClickPaste: () -> Void
    let onCopyOnly: () -> Void
    let onPlainTextPaste: () -> Void
    let onAnnotate: () -> Void
    let onQuickLook: () -> Void
    let onTogglePin: () -> Void
    let onDelete: () -> Void

    private static let imageHeight: CGFloat = 148
    @State private var isHovered = false

    var body: some View {
        let accent = ClipSnapTheme.accent(for: colorScheme)

        ZStack(alignment: .topTrailing) {
            // Main clickable paste surface
            Button(action: onClickPaste) {
                cardBody(accent: accent)
            }
            .buttonStyle(.plain)
            .help("单击立即粘贴到原窗口")

            // Top-right Inline Hover Quick-Actions (sits cleanly in header row — zero content collision)
            if isHovered {
                HStack(spacing: 2) {
                    if item.kind == .image {
                        inlineActionButton("pencil.tip", tint: accent, help: "标注编辑 (E)", action: onAnnotate)
                    }
                    inlineActionButton("eye", help: "高清预览 (Space)", action: onQuickLook)
                    if item.kind != .image {
                        inlineActionButton("doc.plaintext", help: "纯文本粘贴 (⇧↵)", action: onPlainTextPaste)
                    }
                    inlineActionButton(
                        item.isPinned ? "pin.slash.fill" : "pin",
                        tint: item.isPinned ? ClipSnapTheme.pinAmber : .primary,
                        help: item.isPinned ? "取消置顶 (⌘P)" : "置顶保留 (⌘P)",
                        action: onTogglePin
                    )
                    inlineActionButton("trash", tint: ClipSnapTheme.dangerRose, help: "删除 (⌘⌫)", action: onDelete)
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
                .background(
                    Capsule()
                        .fill(colorScheme == .dark ? Color.black.opacity(0.45) : Color.white.opacity(0.95))
                )
                .overlay(
                    Capsule()
                        .strokeBorder(
                            colorScheme == .dark ? Color.white.opacity(0.16) : Color.black.opacity(0.09),
                            lineWidth: 0.6
                        )
                )
                .padding(.top, 7)
                .padding(.trailing, 9)
                .transition(.opacity)
            }

            // Bottom-right subtle Leica/CleanShot viewfinder annotate pill on image cards
            if item.kind == .image {
                VStack {
                    Spacer()
                    Button(action: onAnnotate) {
                        HStack(spacing: 4) {
                            Image(systemName: "pencil.tip")
                                .font(.system(size: 10, weight: .bold))
                            Text("标注")
                                .font(.system(size: 10.5, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background {
                            if isHovered || isSelected {
                                Capsule().fill(ClipSnapTheme.primaryPillGradient)
                            } else {
                                Capsule().fill(Color.black.opacity(0.56))
                            }
                        }
                        .overlay(
                            Capsule()
                                .strokeBorder(Color.white.opacity(0.24), lineWidth: 0.5)
                        )
                    }
                    .buttonStyle(.plain)
                    .help("打开矢量标注画板 (E)")
                    .padding(.trailing, 17)
                    .padding(.bottom, 17)
                }
            }
        }
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.11)) {
                isHovered = hovering
            }
        }
        .contextMenu {
            Button("立即粘贴 (↵)", action: onClickPaste)
            if item.kind == .image {
                Button("标注编辑 (E)", action: onAnnotate)
            } else {
                Button("纯文本粘贴 (⇧↵)", action: onPlainTextPaste)
            }
            Button("仅复制到剪贴板", action: onCopyOnly)
            Button("空格大图/全文预览 (Space)", action: onQuickLook)
            Button(item.isPinned ? "取消置顶 (⌘P)" : "置顶该条 (⌘P)", action: onTogglePin)
            Divider()
            Button("删除记录 (⌘⌫)", role: .destructive, action: onDelete)
        }
    }

    private func cardBody(accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // 1. Editorial Micro-Header Row
            HStack(spacing: 6) {
                SourceAppAvatar(bundleID: item.sourceAppBundleID, kind: item.kind, accent: accent)

                Text(item.sourceAppName ?? "系统剪贴板")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                if item.isPinned {
                    microTag(icon: "pin.fill", text: "置顶", tint: ClipSnapTheme.pinAmber)
                } else if item.isCodeLike {
                    microTag(icon: "chevron.left.forwardslash.chevron.right", text: "代码", tint: accent)
                } else if item.detectedURLHost != nil {
                    microTag(icon: "link", text: "链接", tint: accent)
                } else if item.detectedHexColor != nil {
                    microTag(icon: "paintpalette", text: "色值", tint: accent)
                }

                Text("· \(item.relativeTimeLabel(now: referenceNow))")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)

                Spacer(minLength: 4)

                // Trailing metadata & shortcut keycap (smoothly hides when hover action capsule appears)
                if !isHovered {
                    HStack(spacing: 6) {
                        if item.kind == .text {
                            Text("\(item.characterCount) 字")
                                .font(.system(size: 10, design: .rounded))
                                .foregroundStyle(.tertiary)
                        } else if let sz = item.formattedByteSize {
                            Text(sz)
                                .font(.system(size: 10, design: .rounded))
                                .foregroundStyle(.tertiary)
                        }

                        if index < 9 {
                            KeycapBadge("⌘\(index + 1)", emphasized: isSelected)
                        }
                    }
                }
            }
            .frame(height: 20)

            // 2. Tailored Content Presentation
            switch item.kind {
            case .image:
                imageContent

            case .text:
                textContent(accent: accent)

            case .file:
                fileContent(accent: accent)
            }
        }
        .padding(.leading, isSelected ? 15 : 11)
        .padding(.trailing, 11)
        .padding(.vertical, 9.5)
        .background(
            RoundedRectangle(cornerRadius: 12.5, style: .continuous)
                .fill(ClipSnapTheme.cardFill(isSelected: isSelected, isHovered: isHovered, scheme: colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12.5, style: .continuous)
                .strokeBorder(
                    ClipSnapTheme.cardBorderGradient(isSelected: isSelected, isHovered: isHovered, scheme: colorScheme),
                    lineWidth: isSelected ? 1.15 : 0.75
                )
        )
        .overlay(alignment: .leading) {
            if isSelected {
                Capsule()
                    .fill(ClipSnapTheme.primaryPillGradient)
                    .frame(width: 3, height: 22)
                    .padding(.leading, 5.5)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 12.5, style: .continuous))
    }

    private var imageContent: some View {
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
                    .font(.system(size: 22, weight: .light))
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, maxHeight: Self.imageHeight)
            }

            if let res = item.compactResolutionLabel {
                HStack(spacing: 4) {
                    Image(systemName: "aspectratio")
                        .font(.system(size: 9, weight: .semibold))
                        .opacity(0.85)
                    Text(res)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(
                    Capsule()
                        .fill(Color.black.opacity(0.56))
                )
                .overlay(
                    Capsule()
                        .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5)
                )
                .padding(8)
            }
        }
        .frame(height: Self.imageHeight)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(
                    colorScheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.08),
                    lineWidth: 0.6
                )
        )
    }

    @ViewBuilder
    private func textContent(accent: Color) -> some View {
        if let swatch = item.detectedHexColor {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color(.sRGB, red: swatch.red, green: swatch.green, blue: swatch.blue))
                    .frame(width: 28, height: 28)
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.18), lineWidth: 0.75)
                    )

                VStack(alignment: .leading, spacing: 1.5) {
                    Text(swatch.hexLabel)
                        .font(.system(size: 13.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.primary)
                    Text("RGB(\(Int(round(swatch.red * 255))), \(Int(round(swatch.green * 255))), \(Int(round(swatch.blue * 255))))")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.vertical, 2)
        } else if let host = item.detectedURLHost {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Image(systemName: "globe")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(accent)
                    Text(host)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(accent)
                        .lineLimit(1)
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(accent.opacity(0.75))
                }
                Text((item.textContent ?? "").trimmingCharacters(in: .whitespacesAndNewlines))
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .truncationMode(.middle)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else if item.isCodeLike {
            HStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(accent.opacity(0.65))
                    .frame(width: 2.5)
                    .padding(.vertical, 2)

                Text(item.textContent ?? "")
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(.primary.opacity(0.94))
                    .lineLimit(4)
                    .lineSpacing(2.5)
                    .padding(.leading, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(8)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(
                        colorScheme == .dark
                            ? Color.black.opacity(0.28)
                            : Color.black.opacity(0.038)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(
                        colorScheme == .dark ? Color.white.opacity(0.07) : Color.black.opacity(0.05),
                        lineWidth: 0.5
                    )
            )
        } else {
            Text(item.textContent ?? "")
                .font(.system(size: 13))
                .foregroundStyle(.primary)
                .lineLimit(3)
                .lineSpacing(3)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func fileContent(accent: Color) -> some View {
        let paths = item.filePaths ?? []
        let primaryPath = paths.first ?? ""
        return HStack(spacing: 10) {
            if !primaryPath.isEmpty {
                Image(nsImage: AppIconCache.shared.fileIcon(forPath: primaryPath))
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 28, height: 28)
            } else {
                Image(systemName: "doc.on.doc.fill")
                    .font(.system(size: 17))
                    .foregroundStyle(accent)
                    .frame(width: 28, height: 28)
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.previewTitle)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    if paths.count > 1 {
                        Text("\(paths.count) 项")
                            .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(accent)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(accent.opacity(0.14)))
                    }
                }

                if !primaryPath.isEmpty {
                    Text(primaryPath)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
    }

    private func microTag(icon: String, text: String, tint: Color) -> some View {
        HStack(spacing: 2.5) {
            Image(systemName: icon)
                .font(.system(size: 8.5, weight: .bold))
            Text(text)
                .font(.system(size: 9.5, weight: .semibold))
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 5)
        .padding(.vertical, 1.5)
        .background(Capsule().fill(tint.opacity(0.14)))
    }

    private func inlineActionButton(_ symbol: String, tint: Color = .primary, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 22, height: 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
    }
}

// MARK: - Source Application Micro-Avatar

private struct SourceAppAvatar: View {
    let bundleID: String?
    let kind: ClipboardContentKind
    let accent: Color

    var body: some View {
        if let appIcon = AppIconCache.shared.icon(forBundleID: bundleID) {
            Image(nsImage: appIcon)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 15, height: 15)
                .clipShape(RoundedRectangle(cornerRadius: 3.5, style: .continuous))
        } else {
            let symbol: String = {
                if bundleID == "com.clipsnap.app" { return "viewfinder" }
                switch kind {
                case .image: return "photo"
                case .file: return "folder.fill"
                case .text: return "doc.on.clipboard"
                }
            }()
            Image(systemName: symbol)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(accent)
                .frame(width: 15, height: 15)
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(accent.opacity(0.14))
                )
        }
    }
}

// MARK: - 2-Column Visual Gallery Card

private struct ImageGridCard: View {
    @Environment(\.colorScheme) private var colorScheme
    let item: ClipboardItem
    let index: Int
    let isSelected: Bool
    let thumbnail: NSImage?
    let onPaste: () -> Void
    let onCopyOnly: () -> Void
    let onAnnotate: () -> Void
    let onQuickLook: () -> Void
    let onTogglePin: () -> Void
    let onDelete: () -> Void

    @State private var isHovered = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Button(action: onPaste) {
                cardContent
            }
            .buttonStyle(.plain)
            .help("单击立即粘贴到原窗口")

            if isHovered {
                hoverCapsule
                    .padding(11)
                    .transition(.opacity)
            }
        }
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.11)) {
                isHovered = hovering
            }
        }
        .contextMenu {
            Button("立即粘贴 (↵)", action: onPaste)
            Button("标注编辑 (E)", action: onAnnotate)
            Button("仅复制到剪贴板", action: onCopyOnly)
            Button("高清大图预览 (Space)", action: onQuickLook)
            Button(item.isPinned ? "取消置顶" : "置顶保留", action: onTogglePin)
            Divider()
            Button("删除记录", role: .destructive, action: onDelete)
        }
    }

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .topLeading) {
                CheckerboardBackdrop(squareSize: 8)
                if let thumbnail {
                    Image(nsImage: thumbnail)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(maxWidth: .infinity, maxHeight: 120)
                        .clipped()
                }

                if item.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 18, height: 18)
                        .background(Circle().fill(ClipSnapTheme.pinAmber))
                        .padding(6)
                }
            }
            .frame(height: 120)
            .clipShape(RoundedRectangle(cornerRadius: 8.5, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                    .strokeBorder(
                        colorScheme == .dark ? Color.white.opacity(0.09) : Color.black.opacity(0.07),
                        lineWidth: 0.5
                    )
            )

            HStack(spacing: 4) {
                Text(item.compactResolutionLabel ?? "截图")
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Spacer()

                if index < 9 {
                    KeycapBadge("⌘\(index + 1)", emphasized: isSelected)
                }
            }
            .padding(.horizontal, 2)
        }
        .padding(7.5)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(ClipSnapTheme.cardFill(isSelected: isSelected, isHovered: isHovered, scheme: colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(
                    ClipSnapTheme.cardBorderGradient(isSelected: isSelected, isHovered: isHovered, scheme: colorScheme),
                    lineWidth: isSelected ? 1.15 : 0.75
                )
        )
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var hoverCapsule: some View {
        HStack(spacing: 2) {
            gridIcon("pencil.tip", tint: Color(.sRGB, red: 0.50, green: 0.68, blue: 1.0), help: "标注编辑 (E)", action: onAnnotate)
            gridIcon("eye", tint: .white, help: "大图预览 (Space)", action: onQuickLook)
            gridIcon(
                item.isPinned ? "pin.slash.fill" : "pin",
                tint: item.isPinned ? ClipSnapTheme.pinAmber : .white,
                help: item.isPinned ? "取消置顶" : "置顶",
                action: onTogglePin
            )
            gridIcon("trash", tint: Color(.sRGB, red: 1.0, green: 0.45, blue: 0.48), help: "删除", action: onDelete)
        }
        .padding(.horizontal, 5)
        .padding(.vertical, 3)
        .background(Capsule().fill(Color.black.opacity(0.68)))
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.22), lineWidth: 0.5))
    }

    private func gridIcon(_ symbol: String, tint: Color, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 22, height: 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
    }
}

// MARK: - Sculpted QuickLook Lightbox Sheet

private struct QuickLookOverlayView: View {
    @Environment(\.colorScheme) private var colorScheme
    let item: ClipboardItem
    let fullImage: NSImage?
    let onClose: () -> Void
    let onPaste: () -> Void
    let onPlainTextPaste: (() -> Void)?
    let onEditImage: (() -> Void)?

    var body: some View {
        let accent = ClipSnapTheme.accent(for: colorScheme)

        ZStack {
            Color.black.opacity(colorScheme == .dark ? 0.46 : 0.28)
                .contentShape(Rectangle())
                .onTapGesture(perform: onClose)

            VStack(spacing: 0) {
                // Header
                HStack(spacing: 7) {
                    SourceAppAvatar(bundleID: item.sourceAppBundleID, kind: item.kind, accent: accent)

                    Text(item.sourceAppName ?? "内容预览")
                        .font(.system(size: 12.5, weight: .semibold))
                        .lineLimit(1)

                    Text("· \(item.relativeTimeLabel())")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)

                    if let meta = metadataSummary {
                        Text(meta)
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Color.primary.opacity(0.07)))
                    }

                    Spacer()

                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(.secondary)
                            .frame(width: 24, height: 24)
                            .background(Circle().fill(Color.primary.opacity(0.08)))
                    }
                    .buttonStyle(.plain)
                    .help("关闭预览 (Space / Esc)")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)

                Rectangle()
                    .fill(Color.primary.opacity(0.08))
                    .frame(height: 0.75)

                // Body
                Group {
                    switch item.kind {
                    case .image:
                        ZStack {
                            Color.black.opacity(colorScheme == .dark ? 0.22 : 0.04)
                            if let fullImage {
                                Image(nsImage: fullImage)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .background(CheckerboardBackdrop(squareSize: 10))
                                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.6)
                                    )
                                    .padding(14)
                            }
                        }

                    case .text:
                        ScrollView {
                            VStack(alignment: .leading, spacing: 10) {
                                if let swatch = item.detectedHexColor {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(Color(.sRGB, red: swatch.red, green: swatch.green, blue: swatch.blue))
                                        .frame(height: 76)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .strokeBorder(Color.primary.opacity(0.15), lineWidth: 0.75)
                                        )
                                }

                                Text(item.textContent ?? "")
                                    .font(item.isCodeLike ? .system(size: 12, design: .monospaced) : .system(size: 13.5))
                                    .lineSpacing(3.5)
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(15)
                        }

                    case .file:
                        ScrollView {
                            VStack(alignment: .leading, spacing: 8) {
                                ForEach(item.filePaths ?? [], id: \.self) { path in
                                    HStack(spacing: 9) {
                                        Image(nsImage: AppIconCache.shared.fileIcon(forPath: path))
                                            .resizable()
                                            .frame(width: 22, height: 22)
                                        Text(path)
                                            .font(.system(size: 11.5, design: .monospaced))
                                            .textSelection(.enabled)
                                    }
                                    .padding(8)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(Color.primary.opacity(0.05))
                                    )
                                }
                            }
                            .padding(14)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                Rectangle()
                    .fill(Color.primary.opacity(0.08))
                    .frame(height: 0.75)

                // Footer
                HStack(spacing: 8) {
                    if let onEditImage {
                        Button(action: onEditImage) {
                            HStack(spacing: 5) {
                                Image(systemName: "pencil.tip")
                                    .font(.system(size: 11.5, weight: .semibold))
                                Text("标注编辑")
                                    .font(.system(size: 12, weight: .semibold))
                                KeycapBadge("E", emphasized: true)
                            }
                            .foregroundStyle(accent)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                                    .fill(accent.opacity(0.13))
                            )
                        }
                        .buttonStyle(.plain)
                    } else if let onPlainTextPaste {
                        Button(action: onPlainTextPaste) {
                            HStack(spacing: 5) {
                                Image(systemName: "doc.plaintext")
                                    .font(.system(size: 11, weight: .semibold))
                                Text("纯文本粘贴")
                                    .font(.system(size: 12, weight: .medium))
                                KeycapBadge("⇧↵")
                            }
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                                    .fill(Color.primary.opacity(0.07))
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    Spacer()

                    Button(action: onPaste) {
                        HStack(spacing: 6) {
                            Text("立即粘贴")
                                .font(.system(size: 12.5, weight: .semibold))
                            KeycapBadge("↵", onAccent: true)
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                                .fill(ClipSnapTheme.primaryPillGradient)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.28), lineWidth: 0.6)
                        )
                    }
                    .buttonStyle(.plain)
                }
                .padding(11)
            }
            .background(
                ZStack {
                    VisualEffectBackground(material: .popover, blendingMode: .withinWindow)
                    ClipSnapTheme.windowVeil(for: colorScheme)
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(ClipSnapTheme.panelRimGradient(for: colorScheme), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.32), radius: 20, y: 8)
            .padding(13)
        }
    }

    private var metadataSummary: String? {
        switch item.kind {
        case .image:
            if let res = item.compactResolutionLabel, let sz = item.formattedByteSize {
                return "\(res) · \(sz)"
            }
            return item.resolutionLabel
        case .text:
            return "\(item.characterCount) 字"
        case .file:
            return "\(item.filePaths?.count ?? 0) 项"
        }
    }
}
