import AppKit
import Combine
import SwiftUI

@MainActor
public final class SettingsViewModel: ObservableObject {
    @Published public var settings: AppSettings
    @Published public var accessibilityStatus: PermissionStatus = .unknown
    @Published public var screenRecordingStatus: PermissionStatus = .unknown

    public let isMockBackend: Bool

    private let settingsStore: SettingsStoreProtocol
    private let permissionService: PermissionServiceProtocol
    private let clipboardService: ClipboardServiceProtocol
    private let onHotKeysChanged: (AppSettings) -> Void

    public init(
        settingsStore: SettingsStoreProtocol,
        permissionService: PermissionServiceProtocol,
        clipboardService: ClipboardServiceProtocol,
        isMockBackend: Bool,
        onHotKeysChanged: @escaping (AppSettings) -> Void
    ) {
        self.settingsStore = settingsStore
        self.permissionService = permissionService
        self.clipboardService = clipboardService
        self.isMockBackend = isMockBackend
        self.onHotKeysChanged = onHotKeysChanged
        self.settings = settingsStore.settings
        refreshPermissions()
    }

    public func persistSettings() {
        settingsStore.settings = settings
        onHotKeysChanged(settings)
    }

    public func refreshPermissions() {
        accessibilityStatus = permissionService.accessibilityStatus()
        screenRecordingStatus = permissionService.screenRecordingStatus()
    }

    public func requestAccessibility() {
        permissionService.requestAccessibilityPermission()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.refreshPermissions()
        }
    }

    public func requestScreenRecording() {
        permissionService.requestScreenRecordingPermission()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.refreshPermissions()
        }
    }

    public func relaunchApp() {
        let appURL = Bundle.main.bundleURL
        guard appURL.pathExtension.lowercased() == "app" else { return }
        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = true
        config.arguments = ["--relaunch"]
        NSWorkspace.shared.openApplication(at: appURL, configuration: config) { _, _ in
            DispatchQueue.main.async {
                NSApp.terminate(nil)
            }
        }
    }

    public func resetDefaults() {
        settingsStore.resetToDefaults()
        settings = settingsStore.settings
        onHotKeysChanged(settings)
        HUDToastPresenter.shared.show("已恢复默认偏好设置")
    }

    public func clearUnpinnedHistory() {
        clipboardService.clearUnpinnedHistory()
        HUDToastPresenter.shared.show("已清空未置顶剪贴板记录", symbolName: "trash.fill")
    }
}

private enum SettingsPane: String, CaseIterable, Identifiable {
    case general = "通用"
    case shortcuts = "快捷键"
    case permissions = "系统权限"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .general: return "slider.horizontal.3"
        case .shortcuts: return "command"
        case .permissions: return "checkmark.shield"
        }
    }
}

public struct SettingsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject public var viewModel: SettingsViewModel
    @State private var selectedPane: SettingsPane = .general
    @State private var showClearConfirm = false
    @Namespace private var settingsTabNamespace

    public init(viewModel: SettingsViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        let accent = ClipSnapTheme.accent(for: colorScheme)

        VStack(spacing: 0) {
            headerBar(accent: accent)

            Rectangle()
                .fill(colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.065))
                .frame(height: 0.75)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    switch selectedPane {
                    case .general:
                        generalContent(accent: accent)
                    case .shortcuts:
                        shortcutsContent(accent: accent)
                    case .permissions:
                        permissionsContent(accent: accent)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Rectangle()
                .fill(colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.065))
                .frame(height: 0.75)

            footerBar
        }
        .frame(width: 548, height: 496)
        .background(
            ZStack {
                VisualEffectBackground(material: .underWindowBackground, blendingMode: .behindWindow)
                ClipSnapTheme.windowVeil(for: colorScheme)
            }
        )
        .alert("确认清空未置顶的剪贴板历史？", isPresented: $showClearConfirm) {
            Button("取消", role: .cancel) {}
            Button("确认清空", role: .destructive) {
                viewModel.clearUnpinnedHistory()
            }
        } message: {
            Text("置顶的常用条目将被保留，其余记录与本地缩略图缓存将被清理。")
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            viewModel.refreshPermissions()
        }
    }

    // MARK: - Brand & Sliding Segmented Header

    private func headerBar(accent: Color) -> some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(ClipSnapTheme.primaryPillGradient)
                    .frame(width: 34, height: 34)
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.32), lineWidth: 0.75)
                    .frame(width: 34, height: 34)
                Image(systemName: "bird.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 1.5) {
                Text("ClipSnap")
                    .font(.system(size: 14, weight: .bold))
                Text("极速原生剪贴板与标注")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            HStack(spacing: 3) {
                ForEach(SettingsPane.allCases) { pane in
                    let active = selectedPane == pane
                    Button {
                        withAnimation(.spring(response: 0.20, dampingFraction: 0.86)) {
                            selectedPane = pane
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: pane.symbol)
                                .font(.system(size: 11, weight: active ? .semibold : .medium))
                                .foregroundStyle(active ? accent : .secondary)
                            Text(pane.rawValue)
                                .font(.system(size: 12, weight: active ? .semibold : .medium))
                                .foregroundStyle(active ? Color.primary : Color.secondary)
                                .lineLimit(1)
                        }
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background {
                            if active {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(colorScheme == .dark ? Color.white.opacity(0.13) : Color.white.opacity(0.95))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .strokeBorder(
                                                colorScheme == .dark ? Color.white.opacity(0.18) : Color.black.opacity(0.08),
                                                lineWidth: 0.6
                                            )
                                    )
                                    .matchedGeometryEffect(id: "settingsPanePill", in: settingsTabNamespace)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .fixedSize(horizontal: true, vertical: false)
            .background(
                RoundedRectangle(cornerRadius: 10.5, style: .continuous)
                    .fill(ClipSnapTheme.recessedTrackFill(for: colorScheme))
            )
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 12)
    }

    // MARK: - Tab 1: General

    private func generalContent(accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            SettingsCard(title: "工作流与隐私") {
                settingsToggleRow(
                    icon: "power",
                    tint: ClipSnapTheme.emerald,
                    title: "开机自动启动",
                    subtitle: "登录 macOS 时静默常驻菜单栏，随叫随到",
                    isOn: $viewModel.settings.launchAtLogin
                )

                cardRowDivider

                settingsToggleRow(
                    icon: "arrow.turn.down.left",
                    tint: accent,
                    title: "选中历史后自动粘贴回原窗口",
                    subtitle: "单击卡片或按回车即刻粘贴至刚才的光标处",
                    isOn: $viewModel.settings.autoPasteEnabled
                )

                cardRowDivider

                settingsToggleRow(
                    icon: "lock.shield",
                    tint: ClipSnapTheme.pinAmber,
                    title: "自动避让密码管理器等敏感内容",
                    subtitle: "忽略 1Password、系统钥匙串等标记的机密剪贴",
                    isOn: $viewModel.settings.ignoreConcealedContent
                )
            }

            SettingsCard(title: "存储容量与标注默认项") {
                HStack {
                    rowBadge(icon: "internaldrive", tint: accent)
                    VStack(alignment: .leading, spacing: 1.5) {
                        Text("历史保留上限（不含置顶）")
                            .font(.system(size: 13, weight: .medium))
                        Text("超出条数后自动淘汰最早的未置顶记录")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Picker("", selection: $viewModel.settings.maxHistoryCount) {
                        ForEach(AppSettings.historyCountOptions, id: \.self) { count in
                            Text("\(count) 条").tag(count)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 96)
                    .onChange(of: viewModel.settings.maxHistoryCount) { _, _ in viewModel.persistSettings() }
                }

                cardRowDivider

                HStack {
                    rowBadge(icon: "checkerboard.rectangle", tint: accent)
                    VStack(alignment: .leading, spacing: 1.5) {
                        Text("默认打码方式")
                            .font(.system(size: 13, weight: .medium))
                        Text("区域截图或独立画板中使用马赛克工具的初始样式")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    HStack(spacing: 2) {
                        ForEach(MosaicStyle.allCases) { style in
                            let selected = viewModel.settings.defaultMosaicStyle == style
                            Button {
                                viewModel.settings.defaultMosaicStyle = style
                                viewModel.persistSettings()
                            } label: {
                                Text(style.rawValue)
                                    .font(.system(size: 11.5, weight: selected ? .semibold : .medium))
                                    .foregroundStyle(selected ? accent : .secondary)
                                    .padding(.horizontal, 10)
                                    .frame(height: 24)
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

                cardRowDivider

                HStack {
                    rowBadge(icon: "trash", tint: ClipSnapTheme.dangerRose)
                    VStack(alignment: .leading, spacing: 1.5) {
                        Text("清理本地历史缓存")
                            .font(.system(size: 13, weight: .medium))
                        Text("仅清除未置顶的文本与图片缓存，释放磁盘空间")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        showClearConfirm = true
                    } label: {
                        Text("清空未置顶")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(ClipSnapTheme.dangerRose)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                                    .fill(ClipSnapTheme.dangerRose.opacity(0.12))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func settingsToggleRow(
        icon: String,
        tint: Color,
        title: String,
        subtitle: String,
        isOn: Binding<Bool>
    ) -> some View {
        HStack {
            rowBadge(icon: icon, tint: tint)
            VStack(alignment: .leading, spacing: 1.5) {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .onChange(of: isOn.wrappedValue) { _, _ in
                    viewModel.persistSettings()
                }
        }
    }

    // MARK: - Tab 2: Shortcuts

    private func shortcutsContent(accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            SettingsCard(title: "全局呼出热键") {
                HStack {
                    rowBadge(icon: "sparkles.rectangle.stack", tint: accent)
                    VStack(alignment: .leading, spacing: 1.5) {
                        Text("呼出 / 隐藏剪贴板浮窗")
                            .font(.system(size: 13, weight: .medium))
                        Text("在任意应用中一键调出历史记录")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Picker("", selection: $viewModel.settings.historyShortcut) {
                        ForEach(HotKeyShortcut.historyPresets, id: \.self) { preset in
                            Text(preset.displayLabel).tag(preset)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 148)
                    .onChange(of: viewModel.settings.historyShortcut) { _, _ in viewModel.persistSettings() }
                }

                cardRowDivider

                HStack {
                    rowBadge(icon: "viewfinder", tint: accent)
                    VStack(alignment: .leading, spacing: 1.5) {
                        Text("区域截图与原地标注")
                            .font(.system(size: 13, weight: .medium))
                        Text("框选屏幕松手后直接浮现标注工具坞")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Picker("", selection: $viewModel.settings.captureShortcut) {
                        ForEach(HotKeyShortcut.capturePresets, id: \.self) { preset in
                            Text(preset.displayLabel).tag(preset)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 148)
                    .onChange(of: viewModel.settings.captureShortcut) { _, _ in viewModel.persistSettings() }
                }
            }

            SettingsCard(title: "浮窗与标注画板快捷键") {
                shortcutRow("极速粘贴前 9 条记录", keys: ["⌘1", "…", "⌘9"])
                cardRowDivider
                shortcutRow("纯文本无格式粘贴", keys: ["⇧↵"])
                cardRowDivider
                shortcutRow("空格高清大图 / 长文预览", keys: ["Space"])
                cardRowDivider
                shortcutRow("用矢量画板二次标注图片", keys: ["E", "⌘E"])
                cardRowDivider
                shortcutRow("置顶 / 删除当前选中记录", keys: ["⌘P", "⌘⌫"])
            }
        }
    }

    private func shortcutRow(_ title: String, keys: [String]) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 12.5))
                .foregroundStyle(.primary)
            Spacer()
            HStack(spacing: 4) {
                ForEach(keys, id: \.self) { k in
                    if k == "…" {
                        Text("–")
                            .font(.system(size: 11))
                            .foregroundStyle(.tertiary)
                    } else {
                        KeycapBadge(k)
                    }
                }
            }
        }
    }

    // MARK: - Tab 3: Permissions

    private func permissionsContent(accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            permissionCard(
                icon: "hand.point.up.left.fill",
                title: "辅助功能权限（自动回贴）",
                description: "授权后，单击历史卡片或完成截图标注按回车即可直接粘贴到微信、飞书、终端或浏览器光标处。",
                status: viewModel.accessibilityStatus,
                action: viewModel.requestAccessibility
            )

            permissionCard(
                icon: "viewfinder.circle.fill",
                title: "屏幕录制权限（区域截图）",
                description: "仅在你主动按下 \(viewModel.settings.captureShortcut.displayLabel) 框选屏幕瞬间抓屏，纯本地运行、绝不静默录屏。",
                status: viewModel.screenRecordingStatus,
                action: viewModel.requestScreenRecording
            )

            HStack(spacing: 10) {
                Image(systemName: "info.circle")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                Text("开启「屏幕录制」开关后，点击右侧重启即可立即生效")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)

                Spacer()

                Button {
                    viewModel.refreshPermissions()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11, weight: .semibold))
                        Text("刷新")
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Color.primary.opacity(0.07))
                    )
                }
                .buttonStyle(.plain)

                if viewModel.screenRecordingStatus != .granted || viewModel.accessibilityStatus != .granted {
                    Button {
                        viewModel.relaunchApp()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.system(size: 11, weight: .semibold))
                            Text("重启生效")
                                .font(.system(size: 11.5, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(ClipSnapTheme.primaryPillGradient)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 4)
        }
    }

    private func permissionCard(
        icon: String,
        title: String,
        description: String,
        status: PermissionStatus,
        action: @escaping () -> Void
    ) -> some View {
        let granted = status == .granted
        let statusTint = granted ? ClipSnapTheme.emerald : ClipSnapTheme.pinAmber

        return HStack(alignment: .center, spacing: 13) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(statusTint.opacity(0.14))
                    .frame(width: 38, height: 38)
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(statusTint)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 7) {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))

                    HStack(spacing: 3.5) {
                        Circle()
                            .fill(statusTint)
                            .frame(width: 5.5, height: 5.5)
                        Text(status.label)
                            .font(.system(size: 10.5, weight: .semibold))
                    }
                    .foregroundStyle(statusTint)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(statusTint.opacity(0.13)))
                }

                Text(description)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            if !granted {
                Button(action: action) {
                    Text("前往授权")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(ClipSnapTheme.primaryPillGradient)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(13)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(ClipSnapTheme.cardFill(isSelected: false, isHovered: false, scheme: colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(
                    ClipSnapTheme.cardBorderGradient(isSelected: false, isHovered: false, scheme: colorScheme),
                    lineWidth: 0.75
                )
        )
    }

    // MARK: - Footer & Helpers

    private var footerBar: some View {
        HStack {
            HStack(spacing: 6) {
                Circle()
                    .fill(viewModel.isMockBackend ? ClipSnapTheme.pinAmber : ClipSnapTheme.emerald)
                    .frame(width: 6.5, height: 6.5)
                Text(viewModel.isMockBackend ? "Mock 演示数据模式" : "原生引擎运行中 · 纯本地零联网存储")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                viewModel.resetDefaults()
            } label: {
                Text("恢复默认设置")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4.5)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Color.primary.opacity(0.06))
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .frame(height: 40)
    }

    private func rowBadge(icon: String, tint: Color) -> some View {
        Image(systemName: icon)
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: 26, height: 26)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(tint.opacity(0.13))
            )
            .padding(.trailing, 4)
    }

    private var cardRowDivider: some View {
        Rectangle()
            .fill(colorScheme == .dark ? Color.white.opacity(0.065) : Color.black.opacity(0.055))
            .frame(height: 0.75)
            .padding(.leading, 36)
    }
}

private struct SettingsCard<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.leading, 4)

            VStack(alignment: .leading, spacing: 10) {
                content
            }
            .padding(13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(ClipSnapTheme.cardFill(isSelected: false, isHovered: false, scheme: colorScheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        ClipSnapTheme.cardBorderGradient(isSelected: false, isHovered: false, scheme: colorScheme),
                        lineWidth: 0.75
                    )
            )
        }
    }
}

@MainActor
public final class SettingsWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?

    public func show(viewModel: SettingsViewModel) {
        if let existing = window {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let size = NSSize(width: 548, height: 496)
        let win = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        win.title = "ClipSnap 偏好设置"
        win.titlebarAppearsTransparent = true
        win.isReleasedWhenClosed = false
        win.center()
        win.delegate = self

        let hosting = NSHostingView(rootView: SettingsView(viewModel: viewModel))
        hosting.frame = NSRect(origin: .zero, size: size)
        hosting.autoresizingMask = [.width, .height]
        win.contentView = hosting
        win.setContentSize(size)
        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.window = win
    }

    public func windowWillClose(_ notification: Notification) {
        window?.contentView = nil
        window = nil
    }
}
