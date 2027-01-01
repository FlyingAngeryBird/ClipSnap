<div align="center">

<img src="Resources/AppIcon-1024.png" width="104" height="104" alt="ClipSnap App Icon" />

# ClipSnap

<p>
  <strong>简体中文</strong> &nbsp;|&nbsp; <a href="README_EN.md">English</a>
</p>

**好用、顺手、只有 2.9 MB 的原生 macOS 剪贴板历史 + 截图标注工具**

复制过的内容随时找回 · 截完图原地标注回车直贴 · 历史旧图一键二次编辑

[![Release](https://img.shields.io/github/v/release/FlyingAngeryBird/ClipSnap?style=flat-square&color=0A84FF)](https://github.com/FlyingAngeryBird/ClipSnap/releases/latest)
[![macOS](https://img.shields.io/badge/macOS-14.0%2B-000000?style=flat-square&logo=apple&logoColor=white)](#安装与首次运行)
[![Architecture](https://img.shields.io/badge/Apple%20Silicon%20%7C%20Intel-Universal-555555?style=flat-square)](#安装与首次运行)
[![Size](https://img.shields.io/badge/DMG-2.9%20MB-34C759?style=flat-square)](https://github.com/FlyingAngeryBird/ClipSnap/releases/latest)
[![Dependencies](https://img.shields.io/badge/Swift%20原生-零第三方依赖-F05138?style=flat-square)](Package.swift)
[![License](https://img.shields.io/github/license/FlyingAngeryBird/ClipSnap?style=flat-square)](LICENSE)

<p>
  <a href="https://github.com/FlyingAngeryBird/ClipSnap/releases/download/v0.2.0/ClipSnap-0.2.0-macOS.dmg"><strong>下载 Mac 版 v0.2.0（2.9 MB）</strong></a>
  &nbsp;·&nbsp;
  <a href="#剪贴板到底有多好用">剪贴板有多好用</a>
  &nbsp;·&nbsp;
  <a href="#截图与标注一步到位">截图标注</a>
  &nbsp;·&nbsp;
  <a href="#其次它非常轻">为什么这么轻</a>
  &nbsp;·&nbsp;
  <a href="#安装与首次运行">安装方法</a>
</p>

<br />

<img src="docs/media/ClipSnap.png" alt="ClipSnap 剪贴板历史与截图标注" width="100%" />

</div>

---

## 16 秒看懂怎么用

> 点击动图可观看 1080p 视频（[下载 MP4](https://github.com/FlyingAngeryBird/ClipSnap/raw/refs/heads/main/docs/media/ClipSnap.mp4)）。

[![ClipSnap 16 秒实操演示](docs/media/ClipSnap.gif)](docs/media/ClipSnap.mp4)

---

## 剪贴板到底有多好用

macOS 自带剪贴板只能存 1 条，普通剪贴板工具往往只是一长串干巴巴的文字列表。ClipSnap 把日常复制粘贴里最烦人的细节全解决掉了：

| 常见痛点 | ClipSnap 怎么解决 |
| :--- | :--- |
| **复制新的，旧的就没了** | 自动记录文字、代码、截图、图片和文件，默认存 500 条（最高 1000 条）；常用账号、地址、命令一键 <kbd>⌘</kbd>+<kbd>P</kbd> 置顶，清理也不会删掉。 |
| **翻半天找不到刚才那条** | 按 <kbd>⌥</kbd>+<kbd>V</kbd> 呼出浮窗就能直接打字搜索——**既能搜内容关键词，也能搜来源应用**（比如输“微信”或“Chrome”）。每条记录都带**真实来源 App 图标**，一眼就能认出来。 |
| **选完还要手动再按 ⌘V** | 点一下记录，或直接按 <kbd>⌘</kbd>+<kbd>1</kbd>–<kbd>9</kbd>，**自动贴回原来的输入框**。支持**去格式纯文本粘贴**，从网页复制文字再也不带乱七八糟的字体背景。 |
| **需要连续对照着贴多条** | 点一下顶部固定按钮把浮窗钉在屏幕上，连续点选多条内容依次粘贴，不用反复按快捷键开关窗口。 |
| **色号、网址、代码、图片混在一起乱糟糟** | 自动分类识别：复制 `#0A84FF` 直接显示**色块预览**；链接标出**主域名**；代码用**等宽代码块**显示；截图和图片归入**双列缩略图库**，按 <kbd>Space</kbd> 秒看大图。 |
| **想给历史里的旧图加个箭头或打码** | **普通剪贴板只能贴图，ClipSnap 选中任意历史图片按 <kbd>E</kbd> 就能直接重新标注、打码、裁剪**，不用重截，也不用另外开修图软件。 |

![深色模式剪贴板历史与浅色模式双列图片库](docs/media/History.png)

---

## 截图与标注，一步到位

不用再同时装一个剪贴板工具 + 一个截图工具，ClipSnap 把高频截图和标注直接做进来了：

1. **按 <kbd>⌥</kbd>+<kbd>A</kbd> 框选，松手直接标**  
   框完区域原地弹出标注栏，单键切换常用工具：箭头（<kbd>A</kbd>）、方框（<kbd>R</kbd>）、椭圆（<kbd>O</kbd>）、步骤序号 1/2/3（<kbd>N</kbd>）、荧光高亮（<kbd>H</kbd>）、文字（<kbd>T</kbd>）、马赛克/模糊打码（<kbd>M</kbd>）等。
2. **按 <kbd>Enter</kbd> 直接贴进聊天框或文档**  
   标完敲回车自动贴回原窗口；只想复制按 <kbd>⌘</kbd>+<kbd>C</kbd>，存本地 PNG 按 <kbd>⌘</kbd>+<kbd>S</kbd>。每次截图都会**自动存入剪贴板历史**，回头随时翻出来复用。
3. **复杂修改一键进独立画板**  
   需要裁剪、缩放画布或回头修改旧图时，一键打开 **12 工具独立矢量画板**，支持随时撤销/重做与 Retina 高清导出。

![区域截图框选与原地标注](docs/media/Capture.png)

![独立画板二次编辑历史图片](docs/media/Editor.png)

<details>
<summary><strong>展开查看全部 9 张实机截图</strong></summary>

<br />

| 剪贴板面板 | 截图与标注 | 图库、预览与设置 |
| :--- | :--- | :--- |
| [剪贴板历史](docs/media/screenshots/history.png) | [区域框选](docs/media/screenshots/selection.png) | [双列图片库](docs/media/screenshots/gallery.png) |
| [实时搜索](docs/media/screenshots/search.png) | [原地标注](docs/media/screenshots/annotate.png) | [空格看大图](docs/media/screenshots/preview.png) |
| [深色模式](docs/media/screenshots/dark.png) | [独立画板](docs/media/screenshots/editor.png) | [偏好与权限设置](docs/media/screenshots/settings.png) |

</details>

---

## 其次，它非常轻

很多桌面效率工具基于 Electron 打包，随便一个安装包就是 100–300 MB，后台常驻吃掉几百 MB 内存。ClipSnap 从一开始就坚持纯粹轻量：

- **安装包仅 2.9 MB**：单个 DMG 同时兼容 Apple Silicon 与 Intel 双架构，下载秒完。
- **纯 Swift 原生，零第三方依赖**：直接调用 macOS 原生系统框架（AppKit / SwiftUI / ScreenCaptureKit / SQLite），不套网页壳子，随叫随出不卡顿。
- **后台几乎无感**：窗口关闭后自动回收闲置内存，常驻菜单栏不占资源、不耗电。
- **100% 本地隐私安全**：所有记录只存在你电脑本地的 SQLite 数据库中，不联网、无需登录、无任何数据上报；默认自动忽略密码管理器标记的敏感内容。

---

## 安装与首次运行

**系统要求**：macOS 14.0 及以上（Apple Silicon / Intel 通用）。

### 方式一：直接下载安装（推荐）

1. 下载 [`ClipSnap-0.2.0-macOS.dmg`](https://github.com/FlyingAngeryBird/ClipSnap/releases/download/v0.2.0/ClipSnap-0.2.0-macOS.dmg)（或前往 [Releases](https://github.com/FlyingAngeryBird/ClipSnap/releases/latest)）。
2. 双击 DMG，把 **ClipSnap** 拖进 **Applications（应用程序）**。
3. 打开 **ClipSnap**，顶部菜单栏出现图标即可使用。

<details>
<summary><strong>校验安装包 SHA-256（可选）</strong></summary>

```bash
shasum -a 256 ClipSnap-0.2.0-macOS.dmg
# e372879ee1e1c118d2c8683ebc13b662ff0501c0b38ee5310764b07838bb5c42
```

</details>

<a id="ai-install"></a>

<details>
<summary><strong>方式二：让本机 AI 助手帮你下载并校验安装</strong></summary>

把下方整段发给具备本机终端权限的 AI 助手（如 Codex、Claude Code、Antigravity 等）：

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
> **首次打开提示说明**  
> `v0.2.0` 目前使用本地临时签名，暂未经过 Apple 公证。首次打开若提示“无法验证开发者”，请在确认文件来自本项目 [Releases 页面](https://github.com/FlyingAngeryBird/ClipSnap/releases/tag/v0.2.0) 后，按 [Apple 官方说明](https://support.apple.com/zh-cn/102445) 在 **系统设置 → 隐私与安全性** 中点击 **仍要打开**。

### 系统权限（按需开启，不强制）

| 使用功能 | 所需权限 | 说明 |
| :--- | :--- | :--- |
| 记录剪贴板、搜索、手动粘贴 | **无需权限** | 安装后直接可用 |
| 点一下记录自动贴回原窗口 | **辅助功能** | 授权后免去再按一次 <kbd>⌘</kbd>+<kbd>V</kbd> |
| 区域截图与标注 | **屏幕录制** | 授权后重启 ClipSnap 生效 |

---

## 常用快捷键

| 操作 | 快捷键 | 备注 |
| :--- | :--- | :--- |
| 打开 / 收起剪贴板历史 | <kbd>⌥</kbd> + <kbd>V</kbd> | 可在设置中改用 <kbd>⇧</kbd><kbd>⌘</kbd><kbd>V</kbd> / <kbd>⌃</kbd><kbd>⌥</kbd><kbd>V</kbd> |
| 区域截图 | <kbd>⌥</kbd> + <kbd>A</kbd> | 可在设置中改用 <kbd>⇧</kbd><kbd>⌘</kbd><kbd>X</kbd> / <kbd>⌥</kbd><kbd>S</kbd> |
| 快速选择第 1 – 9 条 | <kbd>⌘</kbd> + <kbd>1</kbd> … <kbd>9</kbd> | 选中直接粘贴 |
| 预览大图 / 长文本 | <kbd>Space</kbd> | 再次按 <kbd>Space</kbd> 或 <kbd>Esc</kbd> 关闭 |
| 编辑历史图片 | <kbd>E</kbd> | 打开独立标注画板 |
| 置顶 / 取消置顶 | <kbd>⌘</kbd> + <kbd>P</kbd> | 清空未置顶时保留 |
| 删除当前记录 | <kbd>⌘</kbd> + <kbd>⌫</kbd> | — |
| 切换分类 | <kbd>Tab</kbd> | 全部 / 文本 / 图片 / 置顶 |
| 截图完成直接粘贴 / 复制 / 保存 | <kbd>Enter</kbd> / <kbd>⌘</kbd><kbd>C</kbd> / <kbd>⌘</kbd><kbd>S</kbd> | 截图框选后可用 |

<details>
<summary><strong>12 款标注工具单键快捷键</strong></summary>

<br />

| 键位 | 工具 | 键位 | 工具 |
| :--- | :--- | :--- | :--- |
| <kbd>V</kbd> | 选择移动 | <kbd>H</kbd> | 荧光高亮 |
| <kbd>R</kbd> | 矩形框 | <kbd>N</kbd> | 序号标记 (1, 2, 3) |
| <kbd>O</kbd> | 椭圆框 | <kbd>S</kbd> | 符号印章 |
| <kbd>A</kbd> | 箭头 | <kbd>T</kbd> | 文字标注 |
| <kbd>L</kbd> | 直线 | <kbd>M</kbd> | 马赛克 / 模糊 |
| <kbd>P</kbd> | 画笔 | <kbd>C</kbd> | 裁剪 |

撤销 / 重做：<kbd>⌘</kbd>+<kbd>Z</kbd> / <kbd>⇧</kbd><kbd>⌘</kbd><kbd>Z</kbd>

</details>

---

<details>
<summary><strong>开发者：从源码构建与项目结构</strong></summary>

需要 macOS 14.0+ 与 Swift 5.10 工具链（无需打开 Xcode）：

```bash
git clone https://github.com/FlyingAngeryBird/ClipSnap.git
cd ClipSnap

swift run ClipSnapVerify       # 运行 54 项内置断言验证
./scripts/build-app.sh         # 编译打包到 build/ClipSnap.app
./scripts/build-app.sh --install  # 编译并安装到 /Applications
./scripts/package-dmg.sh       # 打包 Apple Silicon + Intel 通用 DMG
```

> 启动时传入 `--mock` 可用示例数据预览界面。

```text
ClipSnap
├── Package.swift                      # SwiftPM 工程定义（零第三方依赖）
├── Resources/                         # 应用图标资源
├── Sources/
│   ├── ClipSnapEntry/main.swift       # 应用入口
│   └── ClipSnap/
│       ├── App/                       # 生命周期、菜单栏常驻、单实例守护
│       ├── Contracts/                 # 服务协议定义
│       ├── Models/                    # 剪贴板条目、标注图元、设置与权限模型
│       ├── Core/                      # 剪贴板监听、SQLite 存储、ScreenCaptureKit 截图、全局热键、自动粘贴
│       ├── UI/                        # 浮窗面板、截图遮罩与标注条、12 工具独立画板、设置页
│       └── Mocks/                     # 离线预览 Mock 服务（--mock）
├── Tests/ClipSnapVerify/main.swift    # 独立验证套件（54 项断言）
├── scripts/                           # build-app.sh / package-dmg.sh
└── docs/                              # 文档与演示素材
```

</details>

---

## 反馈与许可证

遇到问题或有功能建议，欢迎提 [Issue](https://github.com/FlyingAngeryBird/ClipSnap/issues) 或 PR。  
本项目采用 [MIT License](LICENSE) 开源。
