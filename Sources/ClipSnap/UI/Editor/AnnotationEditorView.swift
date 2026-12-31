import AppKit
import SwiftUI

public struct AnnotationEditorView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject public var viewModel: AnnotationEditorViewModel

    private let pointerTools: [AnnotationTool] = [.select]
    private let shapeTools: [AnnotationTool] = [.rectangle, .ellipse, .arrow, .line]
    private let freehandTools: [AnnotationTool] = [.pen, .highlighter]
    private let calloutTools: [AnnotationTool] = [.badge, .symbol, .text]
    private let utilityTools: [AnnotationTool] = [.mosaic, .crop]

    public init(viewModel: AnnotationEditorViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        let accent = ClipSnapTheme.accent(for: colorScheme)

        VStack(spacing: 0) {
            primaryToolbar
            subtleBarLine
            contextualInspectorBar(accent: accent)
            subtleBarLine
            canvasStage
            subtleBarLine
            bottomActionBar(accent: accent)
        }
        .frame(minWidth: 840, minHeight: 580)
        .background(
            ZStack {
                VisualEffectBackground(material: .underWindowBackground, blendingMode: .behindWindow)
                ClipSnapTheme.windowVeil(for: colorScheme)
            }
        )
    }

    private var subtleBarLine: some View {
        Rectangle()
            .fill(colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.07))
            .frame(height: 0.75)
    }

    // MARK: - Top Grouped Studio Island Toolbar

    private var primaryToolbar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 3) {
                toolGroup(pointerTools)
                groupDivider
                toolGroup(shapeTools)
                groupDivider
                toolGroup(freehandTools)
                groupDivider
                toolGroup(calloutTools)
                groupDivider
                toolGroup(utilityTools)
            }
            .padding(4)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(ClipSnapTheme.recessedTrackFill(for: colorScheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(
                        colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06),
                        lineWidth: 0.6
                    )
            )

            Spacer()

            HStack(spacing: 5) {
                StudioUtilityButton(symbol: "arrow.uturn.backward", help: "撤销 (⌘Z)", enabled: viewModel.document.canUndo) {
                    viewModel.document.undo()
                }
                StudioUtilityButton(symbol: "arrow.uturn.forward", help: "重做 (⇧⌘Z)", enabled: viewModel.document.canRedo) {
                    viewModel.document.redo()
                }
                if viewModel.document.selectedElementID != nil {
                    StudioUtilityButton(
                        symbol: "trash",
                        tint: ClipSnapTheme.dangerRose,
                        help: "删除选中标注 (Delete)",
                        enabled: true
                    ) {
                        viewModel.document.deleteSelected()
                    }
                }
                StudioUtilityButton(
                    symbol: "arrow.counterclockwise",
                    help: "清空所有标注与裁剪",
                    enabled: !viewModel.document.elements.isEmpty || viewModel.document.cropRect != nil
                ) {
                    viewModel.document.clearAll()
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 9)
    }

    private func toolGroup(_ tools: [AnnotationTool]) -> some View {
        HStack(spacing: 2) {
            ForEach(tools) { tool in
                ToolIconButton(
                    tool: tool,
                    isSelected: viewModel.activeTool == tool
                ) {
                    withAnimation(.spring(response: 0.16, dampingFraction: 0.86)) {
                        viewModel.selectTool(tool)
                    }
                }
            }
        }
    }

    private var groupDivider: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.11))
            .frame(width: 0.75, height: 16)
            .padding(.horizontal, 3)
    }

    // MARK: - Dynamic Contextual Inspector Strip

    private func contextualInspectorBar(accent: Color) -> some View {
        HStack(spacing: 13) {
            HStack(spacing: 6) {
                Image(systemName: viewModel.activeTool.sfSymbolName)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(accent)
                Text(viewModel.activeTool.title)
                    .font(.system(size: 12, weight: .semibold))
                KeycapBadge(viewModel.activeTool.shortcutKey, emphasized: true)
            }

            groupDivider

            if viewModel.activeTool.supportsColorPicker || viewModel.activeTool == .select {
                colorSwatches(accent: accent)
            }

            if viewModel.activeTool.supportsStrokeWidth || viewModel.activeTool == .select {
                strokeWidthPicker(accent: accent)
            }

            switch viewModel.activeTool {
            case .badge:
                HStack(spacing: 8) {
                    Text("下一序号 #\(viewModel.document.nextBadgeNumber)")
                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                    if viewModel.document.nextBadgeNumber > 1 {
                        Button {
                            viewModel.resetBadgeCounter()
                        } label: {
                            Text("归 1")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(accent)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2.5)
                                .background(Capsule().fill(accent.opacity(0.14)))
                        }
                        .buttonStyle(.plain)
                    }
                }

            case .symbol:
                HStack(spacing: 3) {
                    ForEach(AnnotationStampSymbol.allCases) { stamp in
                        let selected = viewModel.selectedStamp == stamp
                        Button {
                            viewModel.selectedStamp = stamp
                        } label: {
                            Text(stamp.rawValue)
                                .font(.system(size: 13.5))
                                .frame(width: 26, height: 24)
                                .background(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(selected ? accent.opacity(0.18) : Color.primary.opacity(0.04))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .strokeBorder(selected ? accent.opacity(0.55) : Color.clear, lineWidth: 0.85)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

            case .text:
                Button {
                    viewModel.textHasBackdrop.toggle()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: viewModel.textHasBackdrop ? "checkmark.square.fill" : "square")
                            .font(.system(size: 12))
                            .foregroundStyle(viewModel.textHasBackdrop ? accent : .secondary)
                        Text("衬底背景框")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.primary)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Color.primary.opacity(0.05))
                    )
                }
                .buttonStyle(.plain)

            case .mosaic:
                HStack(spacing: 2) {
                    ForEach(MosaicStyle.allCases) { style in
                        let selected = viewModel.mosaicStyle == style
                        Button {
                            viewModel.mosaicStyle = style
                        } label: {
                            Text(style.rawValue)
                                .font(.system(size: 11, weight: selected ? .semibold : .medium))
                                .foregroundStyle(selected ? accent : Color.secondary)
                                .padding(.horizontal, 9)
                                .frame(height: 22)
                                .background(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(selected ? accent.opacity(0.16) : Color.clear)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(ClipSnapTheme.recessedTrackFill(for: colorScheme))
                )

                HStack(spacing: 6) {
                    Text("粒度")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Slider(value: $viewModel.mosaicIntensity, in: 6...28)
                        .frame(width: 96)
                }

            case .crop:
                if let crop = viewModel.pendingCropRect, crop.width >= 16, crop.height >= 16 {
                    Text("\(Int(crop.width)) × \(Int(crop.height))")
                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)

                    Button {
                        viewModel.applyPendingCrop()
                    } label: {
                        Text("应用裁剪")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(ClipSnapTheme.primaryPillGradient))
                    }
                    .buttonStyle(.plain)

                    Button {
                        viewModel.cancelPendingCrop()
                    } label: {
                        Text("取消")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Color.primary.opacity(0.07)))
                    }
                    .buttonStyle(.plain)
                } else {
                    Text("在画布上拖拽框选裁剪范围，按回车确认")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }

            default:
                EmptyView()
            }

            Spacer()

            if viewModel.activeTool == .select {
                Text("点击任意标注可拖动调整颜色或按 Delete 删除")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 38)
        .background(colorScheme == .dark ? Color.white.opacity(0.02) : Color.black.opacity(0.018))
    }

    private func colorSwatches(accent: Color) -> some View {
        HStack(spacing: 6) {
            ForEach(AnnotationColor.presets) { preset in
                let selected = viewModel.selectedColor == preset
                Button {
                    viewModel.selectColor(preset)
                } label: {
                    Circle()
                        .fill(preset.swiftUIColor)
                        .frame(width: 16, height: 16)
                        .overlay(
                            Circle()
                                .strokeBorder(Color.primary.opacity(0.24), lineWidth: 0.65)
                        )
                        .padding(2)
                        .overlay(
                            Circle()
                                .strokeBorder(selected ? accent : Color.clear, lineWidth: 1.8)
                        )
                }
                .buttonStyle(.plain)
                .help(preset.name)
            }
        }
    }

    private func strokeWidthPicker(accent: Color) -> some View {
        HStack(spacing: 2) {
            ForEach(AnnotationStrokePreset.allCases) { preset in
                let selected = viewModel.strokePreset == preset
                let dotSize: CGFloat = (preset == .thin) ? 3.5 : ((preset == .medium) ? 5.5 : 8.0)
                Button {
                    viewModel.selectStroke(preset)
                } label: {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(selected ? accent : Color.secondary.opacity(0.72))
                            .frame(width: dotSize, height: dotSize)
                        Text(preset.rawValue)
                            .font(.system(size: 11, weight: selected ? .semibold : .medium))
                            .foregroundStyle(selected ? accent : Color.secondary)
                    }
                    .padding(.horizontal, 7.5)
                    .frame(height: 22)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(selected ? accent.opacity(0.15) : Color.clear)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(ClipSnapTheme.recessedTrackFill(for: colorScheme))
        )
    }

    // MARK: - Calm Atelier Canvas Stage

    private var canvasStage: some View {
        GeometryReader { geo in
            let scaledW = viewModel.document.activeCanvasSize.width * viewModel.zoomScale
            let scaledH = viewModel.document.activeCanvasSize.height * viewModel.zoomScale

            ScrollView([.horizontal, .vertical], showsIndicators: true) {
                ZStack {
                    Color.clear
                        .frame(
                            width: max(geo.size.width, scaledW + 64),
                            height: max(geo.size.height, scaledH + 64)
                        )

                    AnnotationCanvasRepresentable(viewModel: viewModel)
                        .frame(width: scaledW, height: scaledH)
                        .background(CheckerboardBackdrop(squareSize: 11))
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .strokeBorder(
                                    colorScheme == .dark ? Color.white.opacity(0.18) : Color.black.opacity(0.12),
                                    lineWidth: 0.75
                                )
                        )
                        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.42 : 0.16), radius: 18, y: 7)
                }
            }
            .background(
                colorScheme == .dark
                    ? Color(.sRGB, red: 0.075, green: 0.082, blue: 0.105, opacity: 0.92)
                    : Color(.sRGB, red: 0.925, green: 0.935, blue: 0.955, opacity: 0.92)
            )
        }
    }

    // MARK: - Sculpted Bottom Export & Zoom Bar

    private func bottomActionBar(accent: Color) -> some View {
        HStack(spacing: 12) {
            let size = viewModel.document.activeCanvasSize
            HStack(spacing: 8) {
                HStack(spacing: 4.5) {
                    Image(systemName: "aspectratio")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.tertiary)
                    Text("\(Int(size.width)) × \(Int(size.height)) px")
                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                }

                if !viewModel.document.elements.isEmpty {
                    Text("\(viewModel.document.elements.count) 处标注")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(accent.opacity(0.13)))
                }
            }

            groupDivider

            // Recessed Zoom Capsule
            HStack(spacing: 2) {
                Button {
                    viewModel.zoomOut()
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 10.5, weight: .semibold))
                        .frame(width: 24, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button {
                    viewModel.resetZoom()
                } label: {
                    Text("\(Int(round(viewModel.zoomScale * 100)))%")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .frame(minWidth: 44)
                }
                .buttonStyle(.plain)
                .help("点击重置为 100%")

                Button {
                    viewModel.zoomIn()
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 10.5, weight: .semibold))
                        .frame(width: 24, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(ClipSnapTheme.recessedTrackFill(for: colorScheme))
            )

            Spacer()

            StudioActionButton(
                symbol: "square.and.arrow.down",
                title: "保存 PNG",
                shortcut: "⌘S"
            ) {
                viewModel.savePNGToDisk()
            }

            StudioActionButton(
                symbol: "doc.on.clipboard",
                title: "仅复制",
                shortcut: "⌘C"
            ) {
                viewModel.commit(autoPaste: false)
            }

            Button {
                viewModel.commit(autoPaste: true)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 13))
                    Text("完成并粘贴")
                        .font(.system(size: 12.5, weight: .semibold))
                    KeycapBadge("↵", onAccent: true)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .frame(height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(ClipSnapTheme.primaryPillGradient)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.28), lineWidth: 0.6)
                )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }
}

private struct ToolIconButton: View {
    let tool: AnnotationTool
    let isSelected: Bool
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: tool.sfSymbolName)
                .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? Color.white : (isHovered ? Color.primary : Color.primary.opacity(0.85)))
                .frame(width: 30, height: 28)
                .background {
                    if isSelected {
                        RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                            .fill(ClipSnapTheme.primaryPillGradient)
                    } else if isHovered {
                        RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                            .fill(Color.primary.opacity(0.08))
                    }
                }
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help("\(tool.title) (\(tool.shortcutKey))")
    }
}

private struct StudioUtilityButton: View {
    @Environment(\.colorScheme) private var colorScheme
    let symbol: String
    var tint: Color = .primary
    let help: String
    let enabled: Bool
    let action: () -> Void

    @State private var isHovered = false

    private var fillColor: Color {
        guard enabled else { return Color.primary.opacity(0.02) }
        if isHovered {
            return colorScheme == .dark ? Color.white.opacity(0.11) : Color.white.opacity(0.92)
        }
        return colorScheme == .dark ? Color.white.opacity(0.055) : Color.white.opacity(0.66)
    }

    private var strokeColor: Color {
        colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06)
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(enabled ? tint : Color.secondary.opacity(0.35))
                .frame(width: 30, height: 30)
                .background(
                    RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                        .fill(fillColor)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                        .strokeBorder(strokeColor, lineWidth: 0.6)
                )
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .onHover { isHovered = $0 }
        .help(help)
    }
}

private struct StudioActionButton: View {
    @Environment(\.colorScheme) private var colorScheme
    let symbol: String
    let title: String
    let shortcut: String
    let action: () -> Void

    @State private var isHovered = false

    private var fillColor: Color {
        if isHovered {
            return colorScheme == .dark ? Color.white.opacity(0.12) : Color.white.opacity(0.95)
        }
        return colorScheme == .dark ? Color.white.opacity(0.065) : Color.white.opacity(0.72)
    }

    private var strokeColor: Color {
        colorScheme == .dark ? Color.white.opacity(0.11) : Color.black.opacity(0.08)
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5.5) {
                Image(systemName: symbol)
                    .font(.system(size: 12, weight: .medium))
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                KeycapBadge(shortcut)
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, 11)
            .frame(height: 32)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(fillColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(strokeColor, lineWidth: 0.65)
            )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}
