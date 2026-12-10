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
        HUDToastPresenter.shared.show("已恢复默认设置")
    }

    public func clearUnpinnedHistory() {
        clipboardService.clearUnpinnedHistory()
        HUDToastPresenter.shared.show("已清空未置顶剪贴板历史", symbolName: "trash.fill")
    }
}

public struct SettingsView: View {
    @ObservedObject public var viewModel: SettingsViewModel
    @State private var showClearConfirm = false

    public init(viewModel: SettingsViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(spacing: 0) {
            TabView {
                generalTab
                    .tabItem {
                        Label("通用", systemImage: "slider.horizontal.3")
                    }

                shortcutsTab
                    .tabItem {
                        Label("快捷键", systemImage: "command")
                    }

                permissionsTab
                    .tabItem {
                        Label("系统权限", systemImage: "lock.shield")
                    }
            }
            .padding(16)

            Divider().opacity(0.5)

            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(viewModel.isMockBackend ? Color.orange : Color.green)
                        .frame(width: 7, height: 7)
                    Text(viewModel.isMockBackend ? "前端 Mock 预览模式（待 Codex 接入 Core 后端）" : "原生后端引擎已就绪")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("恢复默认") {
                    viewModel.resetDefaults()
                }
                .controlSize(.small)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color.primary.opacity(0.025))
        }
        .frame(width: 520, height: 390)
    }

    // MARK: - Tab 1: General

    private var generalTab: some View {
        Form {
            Section {
                Toggle("开机自动启动", isOn: $viewModel.settings.launchAtLogin)
                    .onChange(of: viewModel.settings.launchAtLogin) { _, _ in viewModel.persistSettings() }

                Toggle("选中历史后自动粘贴回原窗口", isOn: $viewModel.settings.autoPasteEnabled)
                    .onChange(of: viewModel.settings.autoPasteEnabled) { _, _ in viewModel.persistSettings() }

                Toggle("自动忽略密码管理器等敏感内容", isOn: $viewModel.settings.ignoreConcealedContent)
                    .onChange(of: viewModel.settings.ignoreConcealedContent) { _, _ in viewModel.persistSettings() }
            }

            Section {
                Picker("历史保留上限（不含置顶）", selection: $viewModel.settings.maxHistoryCount) {
                    ForEach(AppSettings.historyCountOptions, id: \.self) { count in
                        Text("\(count) 条").tag(count)
                    }
                }
                .onChange(of: viewModel.settings.maxHistoryCount) { _, _ in viewModel.persistSettings() }

                Picker("默认打码方式", selection: $viewModel.settings.defaultMosaicStyle) {
                    ForEach(MosaicStyle.allCases) { style in
                        Text(style.rawValue).tag(style)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: viewModel.settings.defaultMosaicStyle) { _, _ in viewModel.persistSettings() }
            }

            Section {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("清理本地历史缓存")
                            .font(.system(size: 13))
                        Text("仅删除未置顶的文字与图片记录，释放磁盘占用")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("清空未置顶历史", role: .destructive) {
                        showClearConfirm = true
                    }
                }
            }
        }
        .formStyle(.grouped)
        .alert("确认清空未置顶的剪贴板历史？", isPresented: $showClearConfirm) {
            Button("取消", role: .cancel) {}
            Button("确认清空", role: .destructive) {
                viewModel.clearUnpinnedHistory()
            }
        } message: {
            Text("置顶的常用条目将被保留，其余记录与图片缓存将被清理。")
        }
    }

    // MARK: - Tab 2: Shortcuts

    private var shortcutsTab: some View {
        Form {
            Section("全局呼出热键") {
                Picker("剪贴板历史浮窗", selection: $viewModel.settings.historyShortcut) {
                    ForEach(HotKeyShortcut.historyPresets, id: \.self) { preset in
                        Text(preset.displayLabel).tag(preset)
                    }
                }
                .onChange(of: viewModel.settings.historyShortcut) { _, _ in viewModel.persistSettings() }

                Picker("区域截图与标注", selection: $viewModel.settings.captureShortcut) {
                    ForEach(HotKeyShortcut.capturePresets, id: \.self) { preset in
                        Text(preset.displayLabel).tag(preset)
                    }
                }
                .onChange(of: viewModel.settings.captureShortcut) { _, _ in viewModel.persistSettings() }
            }

            Section("面板与编辑器内常用快捷键") {
                shortcutInfoRow(title: "速贴前 9 条历史", keys: "⌘1 – ⌘9")
                shortcutInfoRow(title: "标注编辑当前选中图片", keys: "E / ⌘E")
                shortcutInfoRow(title: "置顶 / 取消置顶", keys: "⌘P")
                shortcutInfoRow(title: "标注完成并粘贴发送", keys: "↵")
                shortcutInfoRow(title: "撤销 / 重做标注", keys: "⌘Z / ⇧⌘Z")
            }
        }
        .formStyle(.grouped)
    }

    private func shortcutInfoRow(title: String, keys: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 12.5))
            Spacer()
            KeycapBadge(keys)
        }
    }

    // MARK: - Tab 3: Permissions

    private var permissionsTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            permissionCard(
                icon: "hand.raised.circle.fill",
                title: "辅助功能权限（用于自动粘贴）",
                description: "授权后，选中历史或完成截图标注按回车即可直接粘贴到微信、文档或浏览器光标处。",
                status: viewModel.accessibilityStatus,
                action: viewModel.requestAccessibility
            )

            permissionCard(
                icon: "rectangle.dashed.badge.record",
                title: "屏幕录制权限（用于区域截图）",
                description: "仅在你按下 \(viewModel.settings.captureShortcut.displayLabel) 主动框选截图时抓屏，后台绝不静默录屏。",
                status: viewModel.screenRecordingStatus,
                action: viewModel.requestScreenRecording
            )

            HStack(spacing: 10) {
                Text("提示：开启「屏幕录制」开关后，需重启一次 ClipSnap 生效")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    viewModel.refreshPermissions()
                } label: {
                    Label("刷新状态", systemImage: "arrow.clockwise")
                        .font(.system(size: 12))
                }
                if viewModel.screenRecordingStatus != .granted || viewModel.accessibilityStatus != .granted {
                    Button {
                        viewModel.relaunchApp()
                    } label: {
                        Label("重启生效", systemImage: "arrow.triangle.2.circlepath")
                            .font(.system(size: 12))
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
            }

            Spacer()
        }
        .padding(.top, 6)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            viewModel.refreshPermissions()
        }
    }

    private func permissionCard(
        icon: String,
        title: String,
        description: String,
        status: PermissionStatus,
        action: @escaping () -> Void
    ) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 24))
                .foregroundStyle(status == .granted ? Color.green : Color.orange)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                    Text(status.label)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(status == .granted ? Color.green : Color.orange)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            Capsule()
                                .fill((status == .granted ? Color.green : Color.orange).opacity(0.14))
                        )
                }
                Text(description)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer()

            if status != .granted {
                Button("前往授权", action: action)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(0.045))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
        )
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

        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 390),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        win.title = "ClipSnap 偏好设置"
        win.isReleasedWhenClosed = false
        win.center()
        win.delegate = self
        let hosting = NSHostingView(rootView: SettingsView(viewModel: viewModel))
        hosting.frame = NSRect(x: 0, y: 0, width: 520, height: 390)
        hosting.autoresizingMask = [.width, .height]
        win.contentView = hosting
        win.setContentSize(NSSize(width: 520, height: 390))
        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.window = win
    }

    public func windowWillClose(_ notification: Notification) {
        window?.contentView = nil
        window = nil
    }
}
