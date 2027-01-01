<div align="center">

<img src="Resources/AppIcon-1024.png" width="112" height="112" alt="ClipSnap App Icon" />

# ClipSnap

<p>
  <strong>简体中文</strong> &nbsp;|&nbsp; <a href="README_EN.md">English</a>
</p>

**原生 macOS 剪贴板历史、区域截图与矢量标注工具**

极致轻量 · 零第三方依赖 · 纯本地存储 · 120Hz 原生流畅体验

[![Release](https://img.shields.io/github/v/release/FlyingAngeryBird/ClipSnap?style=flat-square&color=0A84FF)](https://github.com/FlyingAngeryBird/ClipSnap/releases/latest)
[![macOS](https://img.shields.io/badge/macOS-14.0%2B-000000?style=flat-square&logo=apple&logoColor=white)](#安装与首次运行)
[![Architecture](https://img.shields.io/badge/Arch-Apple%20Silicon%20%7C%20Intel-555555?style=flat-square)](#安装与首次运行)
[![Swift](https://img.shields.io/badge/Swift-5.10-F05138?style=flat-square&logo=swift&logoColor=white)](Package.swift)
[![Dependencies](https://img.shields.io/badge/Dependencies-Zero-34C759?style=flat-square)](Package.swift)
[![License](https://img.shields.io/github/license/FlyingAngeryBird/ClipSnap?style=flat-square)](LICENSE)

<p>
  <a href="https://github.com/FlyingAngeryBird/ClipSnap/releases/download/v0.2.0/ClipSnap-0.2.0-macOS.dmg"><strong>下载 v0.2.0 (Universal DMG · ~2.9 MB)</strong></a>
  &nbsp;·&nbsp;
  <a href="#功能演示">功能演示</a>
  &nbsp;·&nbsp;
  <a href="#核心特性">核心特性</a>
  &nbsp;·&nbsp;
  <a href="#安装与首次运行">安装指南</a>
  &nbsp;·&nbsp;
  <a href="https://github.com/FlyingAngeryBird/ClipSnap/issues">反馈问题</a>
</p>

<br />

<img src="docs/media/ClipSnap.png" alt="ClipSnap 剪贴板浮窗与截图标注总览" width="100%" />

</div>

---

## 为什么选择 ClipSnap

ClipSnap 将日常高频的 **剪贴板历史管理**、**区域截图** 与 **图像二次标注** 整合为一款纯粹的原生 macOS 菜单栏应用。全栈采用 Swift 5.10 与 Apple 原生框架（AppKit / SwiftUI / ScreenCaptureKit / SQLite）构建，**无任何第三方依赖**，Universal 通用安装包仅约 **2.9 MB**。

- **无缝工作流**：剪贴板与截图深度打通——截图自动入库，历史图片一键按 <kbd>E</kbd> 唤起独立画板二次编辑。
- **原生 120Hz 性能**：单遍 `O(N)` 状态预计算、滚动零阴影重绘、20 秒闲置内存回收，常驻后台几乎零负担。
- **隐私优先**：数据完全保存于本地 SQLite 数据库，无云端上传、无遥测统计；支持自动跳过敏感/隐藏剪贴板标记内容。
- **Luminous Atelier 视觉**：亮/暗双模式自适应毛玻璃浮窗、真实来源应用图标与取景器级截图遮罩，与 macOS 浑然一体。

---

## 功能演示

> 点击下方预览图查看 1080p 演示视频（[下载 MP4](https://github.com/FlyingAngeryBird/ClipSnap/raw/refs/heads/main/docs/media/ClipSnap.mp4)）。画面录制自 ClipSnap v0.2.0，使用示例数据。

[![ClipSnap 16 秒核心工作流演示：搜索历史、框选截图、原地标注与二次编辑](docs/media/ClipSnap.gif)](docs/media/ClipSnap.mp4)

---

## 核心特性

### 1. 智能剪贴板历史
按下 <kbd>⌥</kbd> + <kbd>V</kbd> 随时唤起悬浮面板，即时检索文本、图片与文件记录：
- **智能内容识别**：自动展示来源应用图标，内置 **Hex 色值预览块**、**URL 主域名识别** 与 **代码片段高亮样式**。
- **多维分类与双列图库**：支持全部 / 文本 / 图片 / 置顶分类快速切换；图片视图采用双列瀑布缩略图，按 <kbd>Space</kbd> 即刻大图预览。
- **高频键盘流**：支持关键词实时筛选、<kbd>⌘</kbd> + <kbd>1</kbd>–<kbd>9</kbd> 极速直达、置顶常驻与自动回贴到原焦点窗口。

![深色模式剪贴板历史与浅色模式双列图片库](docs/media/History.png)

### 2. 取景器级区域截图与原地标注
基于原生 `ScreenCaptureKit` 驱动，按下 <kbd>⌥</kbd> + <kbd>A</kbd> 即可框选屏幕任意区域：
- **精准构图辅助**：配备白色圆角 L 型取景角标与拖拽三分构图线，精准对齐边缘。
- **松手即标注**：选区确认后弹出分组式毛玻璃工具坞，无需跳转窗口即可画箭头、圈重点、加序号、写说明或打马赛克，随后按 <kbd>⌘</kbd> + <kbd>C</kbd> 复制或 <kbd>⌘</kbd> + <kbd>S</kbd> 导出 PNG。

![区域截图框选与浮动毛玻璃标注工具坞](docs/media/Capture.png)

### 3. 12 工具独立矢量标注画板
从剪贴板历史中选中任意图片并按 <kbd>E</kbd>，即可在低干扰的独立画板中对旧图进行无损矢量编辑、画布缩放与裁剪，并以 Retina 分辨率导出。

![独立矢量画板标注界面](docs/media/Editor.png)

<details>
<summary><strong>展开查看全部 9 张界面截图</strong></summary>

<br />

| 剪贴板面板 | 截图与标注 | 图库、预览与设置 |
| :--- | :--- | :--- |
| [剪贴板历史](docs/media/screenshots/history.png) | [区域框选](docs/media/screenshots/selection.png) | [双列图片库](docs/media/screenshots/gallery.png) |
| [实时关键词搜索](docs/media/screenshots/search.png) | [原地浮动标注](docs/media/screenshots/annotate.png) | [空格大图预览](docs/media/screenshots/preview.png) |
| [深色模式外观](docs/media/screenshots/dark.png) | [独立矢量画板](docs/media/screenshots/editor.png) | [偏好与权限设置](docs/media/screenshots/settings.png) |

</details>

---

## 安装与首次运行

**系统要求**：macOS 14.0 (Sonoma) 及以上，兼容 Apple Silicon 与 Intel 芯片（Universal Binary）。

### 方式一：下载安装包（推荐）

1. 前往 [Releases](https://github.com/FlyingAngeryBird/ClipSnap/releases/latest) 或直接下载 [`ClipSnap-0.2.0-macOS.dmg`](https://github.com/FlyingAngeryBird/ClipSnap/releases/download/v0.2.0/ClipSnap-0.2.0-macOS.dmg)（约 2.9 MB）。
2. 双击打开 DMG，将 **ClipSnap** 拖入 **Applications（应用程序）** 文件夹。
3. 从「应用程序」启动 **ClipSnap**，顶部菜单栏出现应用图标即表示运行就绪。

<details>
<summary><strong>校验安装包 SHA-256（可选）</strong></summary>

```bash
shasum -a 256 ClipSnap-0.2.0-macOS.dmg
# 预期输出：
# e372879ee1e1c118d2c8683ebc13b662ff0501c0b38ee5310764b07838bb5c42
```

</details>

<a id="ai-install"></a>

<details>
<summary><strong>方式二：通过本机 AI 助手自动下载并校验安装</strong></summary>

如果你正在使用具备本机终端能力的 AI 助手（如 Codex、Claude Code、Antigravity 等），可将以下指令完整复制发送给它：

```text
请帮我在这台 Mac 上安装 ClipSnap v0.2.0：
1. 检查系统是否为 macOS 14.0 或更高版本；若已安装旧版，请先告知当前版本，不要直接覆盖。
2. 仅从官方发布地址下载 DMG（保留 macOS 下载安全标记）：
   https://github.com/FlyingAngeryBird/ClipSnap/releases/download/v0.2.0/ClipSnap-0.2.0-macOS.dmg
3. 校验文件 SHA-256，预期值为：
   e372879ee1e1c118d2c8683ebc13b662ff0501c0b38ee5310764b07838bb5c42
   若无法校验或哈希不匹配，请立即停止。
4. 校验通过后将 ClipSnap.app 复制到 /Applications，核对版本并推出镜像。
5. 切勿绕过系统安全检查；遇到系统安全提示或权限请求时请停下交由我本人确认。
```

</details>

> [!NOTE]
> **关于首次启动的开发者验证提示**  
> 当前版本 `v0.2.0` 采用本地 Ad-hoc 签名，尚未加入 Apple Developer 公证计划。首次打开时，macOS Gatekeeper 可能提示“无法验证开发者”。请在确认文件来自本项目官方 [Releases 页面](https://github.com/FlyingAngeryBird/ClipSnap/releases/tag/v0.2.0) 并校验哈希后，参考 [Apple 官方说明](https://support.apple.com/zh-cn/102445) 在 **系统设置 → 隐私与安全性** 中点击 **仍要打开**。如系统提示“应用已损坏”，请停止运行并[提交 Issue](https://github.com/FlyingAngeryBird/ClipSnap/issues)。

---

## 系统权限说明

ClipSnap 遵循最小权限原则，所有权限均**按需授权**。你可以在浮窗右上角齿轮进入 **系统权限** 页查看实时状态：

| 功能场景 | 所需权限 | 说明 |
| :--- | :--- | :--- |
| 记录剪贴板历史、搜索与手动复制 | **无需额外权限** | 开箱即用，选中记录后按 <kbd>⌘</kbd> + <kbd>V</kbd> 粘贴 |
| 选中历史记录后自动粘贴回原窗口 | **辅助功能 (Accessibility)** | 授权后可实现单击/回车直接回填至原焦点输入框 |
| 区域截图与原地标注 | **屏幕录制 (Screen Recording)** | 基于 `ScreenCaptureKit`，授权后重启 ClipSnap 生效 |

---

## 快捷键一览

### 全局与剪贴板浮窗

| 功能 | 默认快捷键 | 备注 |
| :--- | :--- | :--- |
| 呼出 / 收起剪贴板浮窗 | <kbd>⌥</kbd> + <kbd>V</kbd> | 设置中可切换为 <kbd>⇧</kbd><kbd>⌘</kbd><kbd>V</kbd> 或 <kbd>⌃</kbd><kbd>⌥</kbd><kbd>V</kbd> |
| 启动区域截图 | <kbd>⌥</kbd> + <kbd>A</kbd> | 设置中可切换为 <kbd>⇧</kbd><kbd>⌘</kbd><kbd>X</kbd> 或 <kbd>⌥</kbd><kbd>S</kbd> |
| 快速选择第 1 – 9 条记录 | <kbd>⌘</kbd> + <kbd>1</kbd> … <kbd>9</kbd> | 支持单手高频直达 |
| 预览选中的图片或长文本 | <kbd>Space</kbd> | 再次按 <kbd>Space</kbd> 或 <kbd>Esc</kbd> 关闭 |
| 打开独立画板编辑图片 | <kbd>E</kbd> | 适用于剪贴板中的任意历史图片 |
| 置顶 / 取消置顶 | <kbd>⌘</kbd> + <kbd>P</kbd> | 置顶条目不受清理与数量上限影响 |
| 删除当前记录 | <kbd>⌘</kbd> + <kbd>⌫</kbd> | 即刻从本地库移除 |
| 切换分类标签 | <kbd>Tab</kbd> | 全部 / 文本 / 图片 / 置顶 |
| 清空搜索或关闭浮窗 | <kbd>Esc</kbd> | — |

<details>
<summary><strong>标注画板快捷键（12 款矢量工具 + 编辑控制）</strong></summary>

<br />

| 快捷键 | 工具 / 操作 | 快捷键 | 工具 / 操作 |
| :--- | :--- | :--- | :--- |
| <kbd>V</kbd> | 选择移动 | <kbd>N</kbd> | 序号标记 |
| <kbd>R</kbd> | 矩形框 | <kbd>S</kbd> | 符号印章 |
| <kbd>O</kbd> | 椭圆框 | <kbd>T</kbd> | 文字标注 |
| <kbd>A</kbd> | 箭头 | <kbd>M</kbd> | 马赛克 / 模糊 |
| <kbd>L</kbd> | 直线 | <kbd>C</kbd> | 裁剪 |
| <kbd>P</kbd> | 画笔 | <kbd>⌘</kbd> + <kbd>Z</kbd> / <kbd>⇧</kbd><kbd>⌘</kbd><kbd>Z</kbd> | 撤销 / 重做 |
| <kbd>H</kbd> | 荧光高亮 | <kbd>⌘</kbd> + <kbd>C</kbd> / <kbd>⌘</kbd> + <kbd>S</kbd> | 复制结果 / 保存 PNG |

</details>

---

## 隐私与数据管理

- **100% 本地存储**：所有剪贴板记录和截图均保存在本机 SQLite 数据库，无任何网络同步或后台上报。
- **容量可控**：默认保留最近 `500` 条未置顶记录（可在设置中调整为 `100` / `300` / `500` / `1000` 条）。
- **敏感内容保护**：默认开启「忽略隐藏/敏感剪贴板内容」，自动跳过遵循系统敏感标记规范的密码管理器内容；同时支持一键「清空未置顶」与单条删除。

> [!TIP]
> 并非所有第三方应用都会向剪贴板写入敏感类型标记。涉及高敏密码、私钥或验证码时，建议留意并及时单独删除相关记录。

---

## 从源码构建与参与贡献

ClipSnap 使用标准 Swift Package Manager 管理，无需打开 Xcode 即可在命令行完成验证、编译与打包。

### 环境要求
- macOS 14.0+
- Swift 5.10 工具链与 macOS SDK（Xcode 或 Command Line Tools）

### 编译与测试

```bash
git clone https://github.com/FlyingAngeryBird/ClipSnap.git
cd ClipSnap

# 运行内置验证套件（54 项断言，无需 Xcode 工程）
swift run ClipSnapVerify

# 构建原生 .app 包（输出至 build/ClipSnap.app）
./scripts/build-app.sh

# 构建并安装到 /Applications
./scripts/build-app.sh --install

# 生成 Apple Silicon + Intel 双架构 Universal DMG
./scripts/package-dmg.sh
```

> 支持以 `--mock` 参数启动离线示例数据模式，便于 UI 调试与截图预览。

<details>
<summary><strong>项目架构目录</strong></summary>

```text
ClipSnap
├── Package.swift                      # SwiftPM 工程定义（ClipSnapKit / ClipSnap / ClipSnapVerify，零外部依赖）
├── Resources/                         # 应用图标资源（AppIcon.icns / AppIcon-1024.png）
├── Sources/
│   ├── ClipSnapEntry/main.swift       # 应用启动入口
│   └── ClipSnap/
│       ├── App/                       # 生命周期、菜单栏常驻、单实例守护、依赖容器装配
│       ├── Contracts/                 # 强类型前后端服务协议
│       ├── Models/                    # 剪贴板条目、矢量标注图元、设置与权限模型
│       ├── Core/                      # 原生后端引擎（剪贴板监听、SQLite 存储、ScreenCaptureKit 截图、全局热键、自动粘贴、权限检测）
│       ├── UI/
│       │   ├── ClipboardPanel/        # 浮窗主面板、双列截图墙、空格预览
│       │   ├── Capture/               # 全屏取景器遮罩 + 原地毛玻璃标注坞
│       │   ├── Editor/                # 12 工具独立矢量标注画板与 Retina 渲染器
│       │   ├── Settings/              # 通用 / 快捷键 / 系统权限卡片式设置页
│       │   └── Common/                # 毛玻璃组件、HUD 提示与 Luminous Atelier 设计系统
│       └── Mocks/                     # 离线预览与测试用 Mock 服务（支持 --mock）
├── Tests/ClipSnapVerify/main.swift    # 独立验证套件（54 项断言）
├── scripts/
│   ├── build-app.sh                   # 原生编译、签名、打包与安装脚本
│   └── package-dmg.sh                 # 双架构 Universal DMG 打包脚本
└── docs/                              # 设计规范、架构文档与展示素材
```

</details>

### 贡献指南

欢迎通过 [Issues](https://github.com/FlyingAngeryBird/ClipSnap/issues) 提交 Bug 反馈或功能建议（反馈问题时请附上 macOS 版本、ClipSnap 版本及复现步骤，并注意遮蔽截图中的隐私信息）。

提交 Pull Request 时，请简要说明改动动机、验证方式及测试结果；若涉及 UI 调整，建议附上使用示例数据的前后对比截图。

---

## 许可证

本项目基于 [MIT License](LICENSE) 开源。
