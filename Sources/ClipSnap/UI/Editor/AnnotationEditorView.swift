import AppKit
import SwiftUI

public struct AnnotationEditorView: View {
    @ObservedObject public var viewModel: AnnotationEditorViewModel

    public init(viewModel: AnnotationEditorViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(spacing: 0) {
            primaryToolbar
            Divider().opacity(0.6)
            contextualInspectorBar
            Divider().opacity(0.45)
            canvasStage
            Divider().opacity(0.6)
            bottomActionBar
        }
        .frame(minWidth: 820, minHeight: 580)
        .background(VisualEffectBackground(material: .underWindowBackground, blendingMode: .behindWindow))
    }

    // MARK: - Top Primary Studio Toolbar

    private var primaryToolbar: some View {
        HStack(spacing: 6) {
            HStack(spacing: 3) {
                ForEach(AnnotationTool.allCases) { tool in
                    ToolIconButton(
                        tool: tool,
                        isSelected: viewModel.activeTool == tool
                    ) {
                        withAnimation(.spring(response: 0.16, dampingFraction: 0.85)) {
                            viewModel.selectTool(tool)
                        }
                    }
                }
            }
            .padding(4)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.primary.opacity(0.055))
            )

            Spacer()

            HStack(spacing: 6) {
                editorUtilityButton(symbol: "arrow.uturn.backward", help: "撤销 (⌘Z)", enabled: viewModel.document.canUndo) {
                    viewModel.document.undo()
                }
                editorUtilityButton(symbol: "arrow.uturn.forward", help: "重做 (⇧⌘Z)", enabled: viewModel.document.canRedo) {
                    viewModel.document.redo()
                }
                if viewModel.document.selectedElementID != nil {
                    editorUtilityButton(symbol: "trash", help: "删除选中标注 (Delete)", enabled: true) {
                        viewModel.document.deleteSelected()
                    }
                }
                editorUtilityButton(
                    symbol: "arrow.counterclockwise",
                    help: "重置所有标注",
                    enabled: !viewModel.document.elements.isEmpty || viewModel.document.cropRect != nil
                ) {
                    viewModel.document.clearAll()
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }

    // MARK: - Dynamic Contextual Secondary Bar

    private var contextualInspectorBar: some View {
        HStack(spacing: 14) {
            HStack(spacing: 6) {
                Image(systemName: viewModel.activeTool.sfSymbolName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                Text(viewModel.activeTool.title)
                    .font(.system(size: 12, weight: .semibold))
                KeycapBadge(viewModel.activeTool.shortcutKey)
            }

            Divider().frame(height: 16).opacity(0.5)

            if viewModel.activeTool.supportsColorPicker || viewModel.activeTool == .select {
                colorSwatches
            }

            if viewModel.activeTool.supportsStrokeWidth || viewModel.activeTool == .select {
                strokeWidthPicker
            }

            switch viewModel.activeTool {
            case .badge:
                HStack(spacing: 8) {
                    Text("下一个序号：\(viewModel.document.nextBadgeNumber)")
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                    Button("归 1") {
                        viewModel.resetBadgeCounter()
                    }
                    .controlSize(.small)
                }

            case .symbol:
                HStack(spacing: 4) {
                    ForEach(AnnotationStampSymbol.allCases) { stamp in
                        Button {
                            viewModel.selectedStamp = stamp
                        } label: {
                            Text(stamp.rawValue)
                                .font(.system(size: 14))
                                .frame(width: 26, height: 24)
                                .background(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(viewModel.selectedStamp == stamp ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.05))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .strokeBorder(viewModel.selectedStamp == stamp ? Color.accentColor : Color.clear, lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

            case .text:
                Toggle("文字底框", isOn: $viewModel.textHasBackdrop)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 12))

            case .mosaic:
                Picker("", selection: $viewModel.mosaicStyle) {
                    ForEach(MosaicStyle.allCases) { style in
                        Text(style.rawValue).tag(style)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 150)

                HStack(spacing: 6) {
                    Text("强度")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                    Slider(value: $viewModel.mosaicIntensity, in: 6...28)
                        .frame(width: 96)
                }

            case .crop:
                if let crop = viewModel.pendingCropRect, crop.width >= 16, crop.height >= 16 {
                    Text("选区：\(Int(crop.width)) × \(Int(crop.height))")
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                    Button("应用裁剪") {
                        viewModel.applyPendingCrop()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    Button("取消") {
                        viewModel.cancelPendingCrop()
                    }
                    .controlSize(.small)
                } else {
                    Text("在画布上拖拽框选裁剪区域")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }

            default:
                EmptyView()
            }

            Spacer()

            if viewModel.activeTool == .select {
                Text("点击标注可选中拖动，按 Delete 删除")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 38)
        .background(Color.primary.opacity(0.025))
    }

    private var colorSwatches: some View {
        HStack(spacing: 6) {
            ForEach(AnnotationColor.presets) { preset in
                let selected = viewModel.selectedColor == preset
                Button {
                    viewModel.selectColor(preset)
                } label: {
                    Circle()
                        .fill(preset.swiftUIColor)
                        .frame(width: 17, height: 17)
                        .overlay(
                            Circle()
                                .strokeBorder(Color.primary.opacity(0.25), lineWidth: 0.75)
                        )
                        .padding(2)
                        .overlay(
                            Circle()
                                .strokeBorder(selected ? Color.accentColor : Color.clear, lineWidth: 1.8)
                        )
                }
                .buttonStyle(.plain)
                .help(preset.name)
            }
        }
    }

    private var strokeWidthPicker: some View {
        HStack(spacing: 3) {
            ForEach(AnnotationStrokePreset.allCases) { preset in
                let selected = viewModel.strokePreset == preset
                Button {
                    viewModel.selectStroke(preset)
                } label: {
                    Text(preset.rawValue)
                        .font(.system(size: 11, weight: selected ? .semibold : .regular))
                        .foregroundStyle(selected ? Color.accentColor : Color.secondary)
                        .frame(width: 26, height: 22)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(selected ? Color.accentColor.opacity(0.16) : Color.primary.opacity(0.05))
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Center Canvas Stage

    private var canvasStage: some View {
        GeometryReader { geo in
            let scaledW = viewModel.document.activeCanvasSize.width * viewModel.zoomScale
            let scaledH = viewModel.document.activeCanvasSize.height * viewModel.zoomScale

            ScrollView([.horizontal, .vertical], showsIndicators: true) {
                ZStack {
                    Color.clear
                        .frame(
                            width: max(geo.size.width, scaledW + 56),
                            height: max(geo.size.height, scaledH + 56)
                        )

                    AnnotationCanvasRepresentable(viewModel: viewModel)
                        .frame(width: scaledW, height: scaledH)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        .shadow(color: Color.black.opacity(0.26), radius: 14, y: 6)
                        .overlay(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.75)
                        )
                }
            }
            .background(
                ZStack {
                    Color.black.opacity(0.12)
                    CheckerboardBackdrop(squareSize: 12)
                }
            )
        }
    }

    // MARK: - Bottom Export & Zoom Bar

    private var bottomActionBar: some View {
        HStack(spacing: 12) {
            let size = viewModel.document.activeCanvasSize
            HStack(spacing: 8) {
                Text("\(Int(size.width)) × \(Int(size.height)) px")
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(.secondary)

                Text("·")
                    .foregroundStyle(.tertiary)

                Text("\(viewModel.document.elements.count) 处标注")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }

            Divider().frame(height: 16).opacity(0.5)

            // Zoom Controls
            HStack(spacing: 4) {
                Button {
                    viewModel.zoomOut()
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 22, height: 22)
                }
                .buttonStyle(.plain)

                Button {
                    viewModel.resetZoom()
                } label: {
                    Text("\(Int(round(viewModel.zoomScale * 100)))%")
                        .font(.system(size: 11, design: .monospaced))
                        .frame(minWidth: 42)
                }
                .buttonStyle(.plain)
                .help("重置为 100%")

                Button {
                    viewModel.zoomIn()
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 22, height: 22)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.primary.opacity(0.06))
            )

            Spacer()

            Button {
                viewModel.savePNGToDisk()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "square.and.arrow.down")
                        .font(.system(size: 12))
                    Text("保存 PNG")
                        .font(.system(size: 12, weight: .medium))
                    KeycapBadge("⌘S")
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.primary.opacity(0.07))
                )
            }
            .buttonStyle(.plain)

            Button {
                viewModel.commit(autoPaste: false)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "doc.on.clipboard")
                        .font(.system(size: 12))
                    Text("仅复制")
                        .font(.system(size: 12, weight: .medium))
                    KeycapBadge("⌘C")
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.primary.opacity(0.07))
                )
            }
            .buttonStyle(.plain)

            Button {
                viewModel.commit(autoPaste: true)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 13))
                    Text("完成并粘贴")
                        .font(.system(size: 12.5, weight: .semibold))
                    Text("↵")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(Color.white.opacity(0.22)))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 6.5)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.accentColor)
                )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private func editorUtilityButton(symbol: String, help: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(enabled ? Color.primary : Color.secondary.opacity(0.4))
                .frame(width: 28, height: 28)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Color.primary.opacity(enabled ? 0.06 : 0.025))
                )
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .help(help)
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
                .font(.system(size: 13.5, weight: isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? Color.white : Color.primary)
                .frame(width: 30, height: 28)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(isSelected ? Color.accentColor : (isHovered ? Color.primary.opacity(0.08) : Color.clear))
                )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help("\(tool.title) (\(tool.shortcutKey))")
    }
}
