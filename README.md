# ClipSnap · Mac 剪贴板历史与截图标注

![ClipSnap 的剪贴板浮窗，Option + V 打开历史，Option + A 截图标注](docs/media/ClipSnap.png)

**[下载 Mac 版 v0.2.0（DMG）](https://github.com/FlyingAngeryBird/ClipSnap/releases/download/v0.2.0/ClipSnap-0.2.0-macOS.dmg)**　·　**[复制指令，让 AI 帮我安装](#agent-install)**　·　[查看最新版本](https://github.com/FlyingAngeryBird/ClipSnap/releases/latest)　·　[反馈问题](https://github.com/FlyingAngeryBird/ClipSnap/issues)

macOS 14 或更高版本 · Apple 芯片和 Intel Mac 共用一个安装包 · 免费开源 · 历史记录保存在本机

> **下载前请留意**　v0.2.0 使用临时签名，未经过 Apple 公证。首次打开时，macOS 可能提示无法验证开发者。请先确认下载来源，详见下方的首次打开说明。

## 16 秒操作演示

[![在 ClipSnap 中搜索周报、框选图表并标注阅读高峰、预览和编辑旧图](docs/media/ClipSnap.gif)](docs/media/ClipSnap.mp4)

[下载 1080p 无声视频（MP4）](https://github.com/FlyingAngeryBird/ClipSnap/raw/refs/heads/main/docs/media/ClipSnap.mp4)　·　图中使用示例数据，操作画面来自 ClipSnap v0.2.0。

## 安装

### 方式一 · 自己安装

1. 点击上方的 **下载 Mac 版**，双击下载的 `ClipSnap-0.2.0-macOS.dmg`。
2. 把 **ClipSnap** 拖到旁边的 **Applications（应用程序）** 文件夹。
3. 在「应用程序」中打开 **ClipSnap**。看到剪贴板浮窗或屏幕顶部菜单栏的小鸟图标，就说明它正在运行。

<a name="agent-install"></a>

### 方式二 · 让 AI 帮你安装

如果你正在使用 Codex 或其他能联网、能操作这台 Mac 的 AI 助手，点击下方代码块右上角的复制按钮，把整段话发给它即可。无需自己输入终端命令。

```text
请帮我在这台 Mac 上安装 ClipSnap v0.2.0。先检查系统是否为 macOS 14 或更高版本。
如果已经安装，请告诉我现有版本，先不要覆盖。
只从以下项目发布地址下载 DMG，保留 macOS 的下载安全标记。
https://github.com/FlyingAngeryBird/ClipSnap/releases/download/v0.2.0/ClipSnap-0.2.0-macOS.dmg
请核对文件的 SHA-256，预期值为
e372879ee1e1c118d2c8683ebc13b662ff0501c0b38ee5310764b07838bb5c42
如果无法校验或结果不一致，请停止。校验通过后，将 ClipSnap.app 复制到“应用程序”，
核对版本并推出安装镜像。遇到系统安全提示或需要授权时请停下，让我本人确认。
请勿绕过安全检查。安装完成后，告诉我如何首次打开并用 Option + V 找回上一条复制的文字。
```

AI 助手需要在本机具备相应操作权限。首次打开和系统授权由你本人确认。只想查看历史、手动粘贴时，可以暂不开启「辅助功能」和「屏幕录制」。

### 首次打开

如果系统提示无法验证开发者，请先核实文件来自[本项目的发布页](https://github.com/FlyingAngeryBird/ClipSnap/releases/tag/v0.2.0)。只有在确认来源可信并了解风险后，才考虑按 [Apple 官方说明](https://support.apple.com/zh-cn/102445) 在「系统设置 → 隐私与安全性」中选择「仍要打开」。

如果提示应用已损坏或将损害电脑，请停止打开并[报告问题](https://github.com/FlyingAngeryBird/ClipSnap/issues)。

## 第一次试用，找回上一条复制的文字

1. 在备忘录写下「苹果」和「橙子」，先复制「苹果」，再复制「橙子」。
2. 把光标放到空白行，按 **Option + V（⌥V）**，选择「苹果」。
3. 如果文字没有自动出现，按 **Command + V（⌘V）**。看到「苹果」就成功了。

仅查看历史、选中记录并手动粘贴，可以先跳过下面两项授权。

## 按需开启自动粘贴和截图

打开浮窗，点击齿轮进入「系统权限」。

| 想做什么 | 需要的权限 | 如何使用 |
| --- | --- | --- |
| 点一下记录就粘贴到原窗口 | 辅助功能 | 保持「选中历史后自动粘贴回原窗口」开启，在输入框按 ⌥V，点一条记录 |
| 截图并标注 | 屏幕录制 | 授权后重启 ClipSnap，按 ⌥A 拖出选区，松开鼠标后画箭头、加文字或打码 |

## 从历史记录到标注图片

### 找回一张旧图

按 **⌥V** 打开剪贴板，切换到「图片」，选中缩略图后按 **空格键** 查看大图。按 **Esc** 返回列表。

![深色模式的剪贴板历史和浅色模式的双列图片分类](docs/media/History.png)

### 给周报图表标出重点

按 **⌥A**，拖动鼠标框选图表。松开后按 **A** 画箭头，按 **O** 圈出曲线的最高点。按 **⌘C** 复制结果，或按 **⌘S** 保存 PNG。

![框选图表后，在浮动标注栏中选择箭头和椭圆](docs/media/Capture.png)

### 回头再补一行字

在剪贴板历史中选中图片，按 **E** 打开独立画板，选择文字工具，在图片上输入说明。完成后可以只复制、保存 PNG 或粘贴到原窗口。

![独立画板中的周报图表，箭头和文字标出了周六的阅读高峰](docs/media/Editor.png)

<details>
<summary>查看 9 张原始界面截图</summary>

| 剪贴板 | 截图与标注 | 设置与预览 |
| --- | --- | --- |
| [剪贴板历史](docs/media/screenshots/history.png) | [框选截图](docs/media/screenshots/selection.png) | [图片分类](docs/media/screenshots/gallery.png) |
| [搜索周报](docs/media/screenshots/search.png) | [原地标注](docs/media/screenshots/annotate.png) | [空格预览](docs/media/screenshots/preview.png) |
| [深色模式](docs/media/screenshots/dark.png) | [独立画板](docs/media/screenshots/editor.png) | [通用设置](docs/media/screenshots/settings.png) |

</details>

<details>
<summary>更多功能</summary>


- **找内容**　按 ⌥V 后输入关键词，或切换到文本、图片和置顶分类。图片视图以双列展示缩略图，按空格可放大预览。
- **识别内容**　卡片显示来源应用图标，支持预览十六进制色值、识别链接域名和高亮代码片段。
- **标注截图**　按 ⌥A 框选区域，松开鼠标就可以画箭头、加序号、写文字或打马赛克。完成后可复制图片或保存为 PNG。
- **修改旧图**　从历史中选中图片，按 E 打开独立画板，可裁剪图片、缩放画布和添加标注。

</details>

## 常用操作

| 操作 | 快捷键 |
| --- | --- |
| 打开或收起历史，搜索文字、图片和文件记录 | ⌥V |
| 截取屏幕区域 | ⌥A |
| 预览选中的图片或长文本 | 空格键 |
| 重新编辑一张历史图片 | E |
| 置顶或取消置顶 | ⌘P |
| 删除当前记录 | ⌘⌫ |
| 选择第 1 到第 9 条记录 | ⌘1 至 ⌘9 |
| 切换分类 | Tab |
| 清空搜索或关闭浮窗 | Esc |
| 撤销或重做标注 | ⌘Z 或 ⇧⌘Z |

## 隐私和清理

ClipSnap 运行时会记录复制内容，历史保存在本机。默认最多保留 500 条未置顶记录，可在设置中调整。点击「清空未置顶」会保留置顶项目，敏感记录请单独删除。部分应用会将复制内容标记为敏感，ClipSnap 默认忽略这类标记内容。请勿假定所有密码和验证码都能被识别。

## 关注更新和反馈

- 在[仓库首页](https://github.com/FlyingAngeryBird/ClipSnap)点击 **Star** 收藏项目。想收到新版通知，选择 **Watch → Custom → Releases** 并保存。
- [查看版本记录](https://github.com/FlyingAngeryBird/ClipSnap/releases)或[提交问题与建议](https://github.com/FlyingAngeryBird/ClipSnap/issues)。请附上 macOS 版本、ClipSnap 版本和复现步骤，并遮住截图中的隐私信息。

<details>
<summary>开发者指南与贡献方式</summary>

在 macOS 14 或更高版本上准备好 Swift 工具链和 macOS SDK 后，运行以下命令。

```bash
git clone https://github.com/FlyingAngeryBird/ClipSnap.git
cd ClipSnap
swift run ClipSnapVerify
./scripts/build-app.sh
```

构建结果位于 `build/ClipSnap.app`。确认构建结果后，可用 `./scripts/build-app.sh --install` 安装到本机。使用 `./scripts/package-dmg.sh` 可生成兼容 Apple 芯片和 Intel 的 DMG。

提交 Pull Request 时请说明解决的问题、验证步骤和结果。涉及界面变化时，请附上使用示例数据的前后对比图。

```text
ClipSnap
├── Package.swift                      # SwiftPM 工程定义（ClipSnapKit / ClipSnap / ClipSnapVerify）
├── Resources/                         # 应用图标资源（AppIcon.icns / AppIcon-1024.png）
├── Sources/
│   ├── ClipSnapEntry/main.swift       # 应用启动入口
│   └── ClipSnap/
│       ├── App/                       # 生命周期、菜单栏常驻、单实例守护、容器装配
│       ├── Contracts/                 # 强类型前后端服务协议
│       ├── Models/                    # 剪贴板条目、矢量标注图元、设置与权限模型
│       ├── Core/                      # 原生后端引擎（剪贴板监听、SQLite 存储、ScreenCaptureKit 截图、全局热键、自动粘贴、权限检测）
│       ├── UI/
│       │   ├── ClipboardPanel/        # 浮窗主面板、双列截图墙、空格预览
│       │   ├── Capture/               # 全屏选区遮罩 + 原地毛玻璃标注条
│       │   ├── Editor/                # 12 工具独立矢量标注画板与 Retina 渲染器
│       │   ├── Settings/              # 通用 / 快捷键 / 系统权限设置页
│       │   └── Common/                # 毛玻璃组件、HUD 提示与设计系统
│       └── Mocks/                     # 离线预览与测试用 Mock 服务（支持 --mock 启动）
├── Tests/ClipSnapVerify/main.swift    # 无需 Xcode 的独立验证套件（54 项断言）
├── scripts/
│   ├── build-app.sh                   # 原生编译、签名、打包与安装脚本
│   └── package-dmg.sh                 # 双架构 Universal 通用 DMG 打包脚本
└── docs/                              # 产品交互设计规范与架构文档
```

</details>

采用 [MIT 许可证](https://github.com/FlyingAngeryBird/ClipSnap/blob/main/LICENSE)。
