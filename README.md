<div align="center">

<img src="Resources/AppIcon-1024.png" width="128" height="128" alt="ClipSnap App Icon" />

# ClipSnap — 最好用的 Mac 粘贴板

**极致轻量的 macOS 原生剪贴板历史管理 + 区域截图 + 原地矢量标注工具**

[![Platform](https://img.shields.io/badge/macOS-14.0%2B-000000?logo=apple&logoColor=white)](https://www.apple.com/macos/)
[![Architecture](https://img.shields.io/badge/Arch-Apple%20Silicon%20%26%20Intel-blue)](#一安装方式)
[![Tech](https://img.shields.io/badge/Swift-AppKit%20%2B%20SwiftUI-F05138?logo=swift&logoColor=white)](#四技术架构)
[![Size](https://img.shields.io/badge/DMG-2.7%20MB-2ea44f)](#一安装方式)
[![License](https://img.shields.io/badge/License-MIT-brightgreen)](LICENSE)

*零 Electron · 零 WebView · 零云端上传 · 开箱即用*

</div>

---

## 为什么做 ClipSnap？

macOS 自带的剪贴板只能记住最后一条复制内容；而市面上的第三方工具，要么基于 Electron 动辄占几百 MB 内存，要么收费昂贵，要么只有纯文本历史、截完图还得再开别的软件画箭头和打码。

**ClipSnap** 的目标很简单：**做一款功能丰富但极致轻量、拿到手就能顺手用到老的 Mac 粘贴板**——把「剪贴板历史」「区域截图」「截图标注」「一键回贴」真正打通成一条丝滑的本地工作流。

---

## 核心能力与优势特点

### 1. 极致轻量，纯原生构建
- **100% 原生 Swift + AppKit + SwiftUI + CoreGraphics + ScreenCaptureKit**，没有任何 Electron / WebView 壳子，零重型第三方依赖。
- **双架构通用安装包仅约 2.7 MB**，同时原生支持 Apple Silicon（M 系列芯片）与 Intel Mac。
- **闲置内存回收**：剪贴板浮窗关闭后自动释放视图与缩略图缓存，常驻菜单栏几乎零存在感。

### 2. 全能剪贴板历史（文字 / 代码 / 图片 / 文件）
- **自动无感留档**：复制过的文本、代码片段、截图、图片、访达文件路径自动持久化到本地 SQLite 数据库，重启电脑历史不丢失。
- **高效检索与分类**：支持即时关键词搜索，按 `全部` / `文字` / `图片` / `文件` / `置顶` 一键筛选；`图片` 视图自动切换为双列瀑布流截图墙。
- **隐私自动避让**：纯本地运行、绝不联网上传；支持对密码管理器或敏感内容的避让机制。
- **极速单击回贴**：`⌥V` 随时呼出 `418×612` 琉璃微光毛玻璃浮窗，**鼠标单击**、按 `Enter` 或按 `⌘1–9` 立刻回贴到微信、飞书、文档、终端或浏览器光标处。
- **智能内容语义识别**：真实展示来源应用图标，自动识别 `#HEX` 色值并渲染实时色块、提取链接主域名、高亮代码块与文件图标。
- **空格大图预览 & 固定置顶**：选中任意卡片按 `Space` 弹出高清预览；支持将浮窗固定在屏幕最前，方便连续对照粘贴。

### 3. 区域截图 + 原地毛玻璃标注（标完直接发）
- 按 `⌥A` 启动全屏区域框选截图，松手瞬间就在选区下方弹出**原地毛玻璃标注工具条**，不用切换窗口：
  - **9 大高频标注工具**：矩形框、椭圆、箭头、自由画笔、荧光笔、自动递增序号圆标（`① ② ③`）、常用符号贴纸、行内文字输入、真实像素化/高斯模糊马赛克。
  - **随时撤销 / 重做**：矢量绘制可无损回退，标完一键写入剪贴板或直接粘贴发送，也支持一键保存高清 PNG。

### 4. 独立 12 工具专业矢量标注画板
- 在剪贴板历史里选中任意旧截图按 `E`，或在原地截图工具条点 `⤢` 弹出独立编辑器：
  - 新增**选中与拖拽二次编辑**、直线、三分法构图裁剪、画布缩放与 Retina 高清合成导出。
  - 以前截过的任何图，随时翻出来补个箭头、打个马赛克、重新发给同事。

---

## 一、安装方式

### 方式一：直接下载 DMG 安装包（推荐，普通用户开箱即用）

1. 前往本仓库右侧的 **[Releases](../../releases)** 页面，下载最新的 `ClipSnap-x.x.x-macOS.dmg`。
2. 双击打开 `.dmg`，将 **ClipSnap** 拖入旁边的 **Applications（应用程序）** 文件夹。
3. **首次打开放行说明**（因本项目为免费开源个人构建，未购买苹果付费企业公证，首次从浏览器下载打开会被 macOS Gatekeeper 拦截，任选以下一种放行一次即可，之后永不再提示）：
   - **最快方式（终端一行命令）**：打开「终端」，执行：
     ```bash
     xattr -cr /Applications/ClipSnap.app
     ```
     执行完直接双击「应用程序」里的 **ClipSnap** 即可启动。
   - **纯图形界面方式**：先双击一次 ClipSnap 看到拦截提示后点「完成」→ 打开「系统设置 → 隐私与安全性」→ 滑到页面最底部点击「仍要打开」并输入开机密码。

### 方式二：从源码一键编译（开发者，无需安装 Xcode）

仅需 macOS 14.0+ 及 Apple Command Line Tools（Swift 6+），**不需要下载几十 GB 的 Xcode**：

```bash
# 1. 克隆仓库
git clone <你的仓库地址>
cd ClipSnap

# 2. 运行自动化验证套件（54 项核心逻辑与渲染自检，零外部测试依赖）
swift run ClipSnapVerify

# 3. 编译原生 Release .app 到本地 build/ClipSnap.app
chmod +x scripts/build-app.sh scripts/package-dmg.sh
./scripts/build-app.sh

# 4. 确认体验无误后，一键安装到 /Applications/ClipSnap.app
./scripts/build-app.sh --install

# （可选）打包 Apple Silicon + Intel 双架构通用 .dmg 分发镜像
./scripts/package-dmg.sh
```

> **开发者权限小贴士**：在 macOS 15+ 上，如果你需要频繁修改源码并重新编译，建议在「钥匙串访问 → 证书助理 → 创建证书」中创建一个名为 `ClipSnap CodeSign` 的本地自签名「代码签名」证书。`scripts/build-app.sh` 会自动识别并使用该证书签名，避免每次重编译后系统重置「辅助功能」与「屏幕录制」权限。

---

## 二、首次使用与系统权限配置

启动后，屏幕顶部菜单栏会出现一只极简小鸟图标：
- **左键点击**：呼出 / 收起剪贴板历史浮窗
- **右键点击**：打开快捷菜单（区域截图、偏好设置、退出）

为了启用完整的「单击自动粘贴」与「区域截图」能力，请点击浮窗右上角齿轮图标 → **系统权限**：

| 权限项 | 用途说明 | 隐私承诺 |
| :--- | :--- | :--- |
| **辅助功能** | 选中历史卡片或完成截图标注后，自动把内容直接粘贴到你刚才的光标处 | 仅在触发粘贴时发送标准 `⌘V` 事件 |
| **屏幕录制** | 按下 `⌥A` 时截取你框选的屏幕区域 | 仅在主动截图瞬间抓屏，后台绝不静默录屏 |

> 开启「屏幕录制」开关后，点击界面上的 **「重启生效」** 即可立刻使用截图。

---

## 三、快捷键速查表

| 场景 | 快捷键 | 功能说明 |
| :--- | :--- | :--- |
| **全局** | `⌥ V` | 呼出 / 收起剪贴板历史浮窗（可在设置中自定义） |
| **全局** | `⌥ A` | 启动区域截图 + 原地标注（可在设置中自定义） |
| **剪贴板浮窗** | `单击` / `Enter` | 立即粘贴当前条目到原窗口 |
| **剪贴板浮窗** | `⌘ 1` ~ `⌘ 9` | 极速粘贴第 1 ~ 9 条记录 |
| **剪贴板浮窗** | `↑` / `↓` | 上下选择历史条目 |
| **剪贴板浮窗** | `Space` | 空格键高清大图 / 长文本快速预览 |
| **剪贴板浮窗** | `E` | 用独立标注画板二次编辑选中的图片 |
| **剪贴板浮窗** | `⌘ P` | 置顶 / 取消置顶当前条目 |
| **剪贴板浮窗** | `⌘ ⌫` | 删除当前条目 |
| **剪贴板浮窗** | `Tab` | 切换分类标签（全部 / 文字 / 图片 / 文件 / 置顶） |
| **剪贴板浮窗** | `Esc` | 清空搜索词或关闭浮窗 |
| **标注 / 截图** | `⌘ Z` / `⇧⌘ Z` | 撤销 / 重做矢量标注 |

---

## 四、技术架构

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

---

## 五、开源协议

本项目基于 **[MIT License](LICENSE)** 开源，欢迎 Star、Fork、提 Issue 与 PR 一起把它打磨得更顺手！
