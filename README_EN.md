<div align="center">

<img src="Resources/AppIcon-1024.png" width="112" height="112" alt="ClipSnap App Icon" />

# ClipSnap

<p>
  <a href="README.md">简体中文</a> &nbsp;|&nbsp; <strong>English</strong>
</p>

**Native macOS Clipboard History, Area Screenshot & Vector Annotation Tool**

Ultra-lightweight · Zero External Dependencies · Local-first Privacy · 120Hz Native Fluidity

[![Release](https://img.shields.io/github/v/release/FlyingAngeryBird/ClipSnap?style=flat-square&color=0A84FF)](https://github.com/FlyingAngeryBird/ClipSnap/releases/latest)
[![macOS](https://img.shields.io/badge/macOS-14.0%2B-000000?style=flat-square&logo=apple&logoColor=white)](#installation--first-launch)
[![Architecture](https://img.shields.io/badge/Arch-Apple%20Silicon%20%7C%20Intel-555555?style=flat-square)](#installation--first-launch)
[![Swift](https://img.shields.io/badge/Swift-5.10-F05138?style=flat-square&logo=swift&logoColor=white)](Package.swift)
[![Dependencies](https://img.shields.io/badge/Dependencies-Zero-34C759?style=flat-square)](Package.swift)
[![License](https://img.shields.io/github/license/FlyingAngeryBird/ClipSnap?style=flat-square)](LICENSE)

<p>
  <a href="https://github.com/FlyingAngeryBird/ClipSnap/releases/download/v0.2.0/ClipSnap-0.2.0-macOS.dmg"><strong>Download v0.2.0 (Universal DMG · ~2.9 MB)</strong></a>
  &nbsp;·&nbsp;
  <a href="#demo">Demo</a>
  &nbsp;·&nbsp;
  <a href="#core-features">Features</a>
  &nbsp;·&nbsp;
  <a href="#installation--first-launch">Installation</a>
  &nbsp;·&nbsp;
  <a href="https://github.com/FlyingAngeryBird/ClipSnap/issues">Issues</a>
</p>

<br />

<img src="docs/media/ClipSnap.png" alt="ClipSnap floating clipboard HUD and screenshot annotation overview" width="100%" />

</div>

---

## Why ClipSnap

ClipSnap unifies **clipboard history management**, **area screen capture**, and **vector image annotation** into one pure native macOS menu bar utility. Built entirely in Swift 5.10 on Apple system frameworks (AppKit, SwiftUI, ScreenCaptureKit, and SQLite) with **zero third-party dependencies**, the Universal binary weighs only **~2.9 MB**.

- **Unified Workflow**: Captures flow directly into your clipboard history—select any past image and press <kbd>E</kbd> to reopen it in the standalone vector editor.
- **120Hz Native Performance**: Single-pass `O(N)` filter state precomputation, zero shadow redraw during scrolling, and 20-second idle memory reclamation keep background overhead negligible.
- **Privacy First**: Everything stays in a local SQLite database with zero cloud sync and zero telemetry. Concealed/sensitive pasteboard items are ignored by default.
- **Luminous Atelier UI**: Adaptive light/dark frosted-glass HUD, authentic source-app icons, and a viewfinder-grade capture overlay that feels right at home on macOS.

---

## Demo

> Click the preview below to watch the 1080p walkthrough ([Download MP4](https://github.com/FlyingAngeryBird/ClipSnap/raw/refs/heads/main/docs/media/ClipSnap.mp4)). Recorded on ClipSnap v0.2.0 using sample data.

[![ClipSnap 16-second workflow demo: searching history, capturing regions, inline annotation, and re-editing](docs/media/ClipSnap.gif)](docs/media/ClipSnap.mp4)

---

## Core Features

### 1. Intelligent Clipboard History
Press <kbd>⌥</kbd> + <kbd>V</kbd> anywhere to summon the floating panel and instantly filter text, images, and file entries:
- **Rich Content Recognition**: Displays real source-app icons, inline **Hex color swatches**, **URL domain badges**, and **code snippet styling**.
- **Categorized Views & Dual-Column Gallery**: Switch seamlessly across All, Text, Images, and Pinned tabs; browse screenshots in a dual-column gallery and press <kbd>Space</kbd> for Quick Look-style previews.
- **Keyboard-First Speed**: Real-time search, <kbd>⌘</kbd> + <kbd>1</kbd>–<kbd>9</kbd> instant selection, pinned favorites, and automatic paste-back to the previously focused app.

![Dark mode clipboard history and light mode dual-column image gallery](docs/media/History.png)

### 2. Viewfinder-Grade Area Capture & Inline Annotation
Powered by native `ScreenCaptureKit`, press <kbd>⌥</kbd> + <kbd>A</kbd> to capture any region on screen:
- **Precision Framing**: Rounded L-bracket corner guides and rule-of-thirds overlay lines while dragging.
- **Annotate on Release**: A grouped frosted-glass toolbar appears immediately around your selection—draw arrows, ellipses, numbered badges, text callouts, or mosaic redactions, then press <kbd>⌘</kbd> + <kbd>C</kbd> to copy or <kbd>⌘</kbd> + <kbd>S</kbd> to save as PNG.

![Area capture overlay with floating glass annotation dock](docs/media/Capture.png)

### 3. 12-Tool Standalone Vector Editor
Select any image in your clipboard history and press <kbd>E</kbd> to open a distraction-free vector studio supporting non-destructive editing, canvas zoom, cropping, and crisp Retina export.

![Standalone vector annotation editor](docs/media/Editor.png)

<details>
<summary><strong>View All 9 Interface Screenshots</strong></summary>

<br />

| Clipboard Panel | Capture & Annotation | Gallery, Preview & Settings |
| :--- | :--- | :--- |
| [Clipboard History](docs/media/screenshots/history.png) | [Region Selection](docs/media/screenshots/selection.png) | [Dual-Column Gallery](docs/media/screenshots/gallery.png) |
| [Instant Search](docs/media/screenshots/search.png) | [Inline Annotation](docs/media/screenshots/annotate.png) | [Spacebar Preview](docs/media/screenshots/preview.png) |
| [Dark Mode](docs/media/screenshots/dark.png) | [Standalone Editor](docs/media/screenshots/editor.png) | [Preferences & Permissions](docs/media/screenshots/settings.png) |

</details>

---

## Installation & First Launch

**Requirements**: macOS 14.0 (Sonoma) or later. Universal binary supporting both Apple Silicon and Intel Macs.

### Option 1: Direct Download (Recommended)

1. Visit [Releases](https://github.com/FlyingAngeryBird/ClipSnap/releases/latest) or download [`ClipSnap-0.2.0-macOS.dmg`](https://github.com/FlyingAngeryBird/ClipSnap/releases/download/v0.2.0/ClipSnap-0.2.0-macOS.dmg) (~2.9 MB).
2. Open the DMG and drag **ClipSnap** into **Applications**.
3. Launch **ClipSnap** from Applications. The menu bar icon confirms it is running.

<details>
<summary><strong>Verify SHA-256 Checksum (Optional)</strong></summary>

```bash
shasum -a 256 ClipSnap-0.2.0-macOS.dmg
# Expected output:
# e372879ee1e1c118d2c8683ebc13b662ff0501c0b38ee5310764b07838bb5c42
```

</details>

<a id="ai-install"></a>

<details>
<summary><strong>Option 2: Install & Verify via a Local AI Assistant</strong></summary>

If you use a local AI coding assistant with terminal access (such as Codex, Claude Code, or Antigravity), copy and send the prompt below:

```text
Please install ClipSnap v0.2.0 on this Mac:
1. Verify macOS is 14.0 or later. If ClipSnap is already installed, report the existing version first and do not overwrite it.
2. Download the DMG only from the official release URL while preserving macOS quarantine metadata:
   https://github.com/FlyingAngeryBird/ClipSnap/releases/download/v0.2.0/ClipSnap-0.2.0-macOS.dmg
3. Verify its SHA-256 checksum matches:
   e372879ee1e1c118d2c8683ebc13b662ff0501c0b38ee5310764b07838bb5c42
   Stop immediately if verification fails or does not match.
4. Copy ClipSnap.app to /Applications, confirm the version, and eject the disk image.
5. Do not bypass macOS security checks; pause for my confirmation whenever a system security or permission prompt appears.
```

</details>

> [!NOTE]
> **First-Launch Gatekeeper Notice**  
> Release `v0.2.0` is ad-hoc signed and not yet notarized through the Apple Developer Program. On first launch, macOS Gatekeeper may warn that the developer cannot be verified. After confirming the download comes from the official [Releases page](https://github.com/FlyingAngeryBird/ClipSnap/releases/tag/v0.2.0) and matches the checksum above, follow [Apple's official instructions](https://support.apple.com/en-us/102445) under **System Settings → Privacy & Security → Open Anyway**. If macOS reports the app as damaged, do not open it and [file an issue](https://github.com/FlyingAngeryBird/ClipSnap/issues).

---

## System Permissions

ClipSnap follows the principle of least privilege—every permission is optional and requested only when needed. Check live permission status anytime from the gear menu (**Settings → System Permissions**):

| Capability | Required Permission | Details |
| :--- | :--- | :--- |
| Record history, search & manual copy | **None** | Works out of the box; select an item and press <kbd>⌘</kbd> + <kbd>V</kbd> to paste |
| Auto-paste selected history into the active app | **Accessibility** | Enables one-click / Enter paste-back to the previous focus window |
| Area screenshot & inline annotation | **Screen Recording** | Powered by `ScreenCaptureKit`; restart ClipSnap after granting |

---

## Keyboard Shortcuts

### Global & Clipboard Panel

| Action | Default Shortcut | Notes |
| :--- | :--- | :--- |
| Toggle clipboard panel | <kbd>⌥</kbd> + <kbd>V</kbd> | Configurable presets: <kbd>⇧</kbd><kbd>⌘</kbd><kbd>V</kbd> or <kbd>⌃</kbd><kbd>⌥</kbd><kbd>V</kbd> |
| Start area capture | <kbd>⌥</kbd> + <kbd>A</kbd> | Configurable presets: <kbd>⇧</kbd><kbd>⌘</kbd><kbd>X</kbd> or <kbd>⌥</kbd><kbd>S</kbd> |
| Quick-select items 1 – 9 | <kbd>⌘</kbd> + <kbd>1</kbd> … <kbd>9</kbd> | One-handed instant access |
| Preview selected image or long text | <kbd>Space</kbd> | Press <kbd>Space</kbd> or <kbd>Esc</kbd> again to close |
| Open image in standalone editor | <kbd>E</kbd> | Works on any image in clipboard history |
| Pin / Unpin item | <kbd>⌘</kbd> + <kbd>P</kbd> | Pinned items are exempt from pruning & clear-all |
| Delete selected item | <kbd>⌘</kbd> + <kbd>⌫</kbd> | Removes immediately from local storage |
| Switch category tab | <kbd>Tab</kbd> | All / Text / Images / Pinned |
| Clear search or dismiss panel | <kbd>Esc</kbd> | — |

<details>
<summary><strong>Annotation Studio Shortcuts (12 Vector Tools + Controls)</strong></summary>

<br />

| Shortcut | Tool / Action | Shortcut | Tool / Action |
| :--- | :--- | :--- | :--- |
| <kbd>V</kbd> | Select / Move | <kbd>N</kbd> | Numbered Badge |
| <kbd>R</kbd> | Rectangle | <kbd>S</kbd> | Symbol Stamp |
| <kbd>O</kbd> | Ellipse | <kbd>T</kbd> | Text Callout |
| <kbd>A</kbd> | Arrow | <kbd>M</kbd> | Mosaic / Blur |
| <kbd>L</kbd> | Line | <kbd>C</kbd> | Crop |
| <kbd>P</kbd> | Pen | <kbd>⌘</kbd> + <kbd>Z</kbd> / <kbd>⇧</kbd><kbd>⌘</kbd><kbd>Z</kbd> | Undo / Redo |
| <kbd>H</kbd> | Highlighter | <kbd>⌘</kbd> + <kbd>C</kbd> / <kbd>⌘</kbd> + <kbd>S</kbd> | Copy Image / Save PNG |

</details>

---

## Privacy & Data

- **100% Local Storage**: All clipboard history and captured screenshots live strictly in a local SQLite database—no cloud sync, no analytics.
- **Configurable Retention**: Retains up to `500` unpinned items by default (configurable to `100` / `300` / `500` / `1000`).
- **Concealed Content Filtering**: Automatically ignores clipboard entries marked as sensitive/concealed by compliant password managers (`ignoreConcealedContent` enabled by default), with one-click "Clear Unpinned" and per-item deletion.

> [!TIP]
> Not every third-party app tags sensitive clipboard entries. Please manually remove sensitive passwords, private keys, or verification codes when needed.

---

## Building from Source & Contributing

ClipSnap is managed via Swift Package Manager and can be verified, compiled, and packaged entirely from the command line without opening Xcode.

### Prerequisites
- macOS 14.0+
- Swift 5.10 toolchain & macOS SDK (Xcode or Command Line Tools)

### Build & Verify

```bash
git clone https://github.com/FlyingAngeryBird/ClipSnap.git
cd ClipSnap

# Run the standalone verification suite (54 assertions, no Xcode project required)
swift run ClipSnapVerify

# Build native .app bundle (outputs to build/ClipSnap.app)
./scripts/build-app.sh

# Build and install directly to /Applications
./scripts/build-app.sh --install

# Package a Universal DMG (Apple Silicon + Intel)
./scripts/package-dmg.sh
```

> Pass `--mock` at launch to run with offline sample data for UI development and screenshots.

<details>
<summary><strong>Project Architecture</strong></summary>

```text
ClipSnap
├── Package.swift                      # SwiftPM manifest (ClipSnapKit / ClipSnap / ClipSnapVerify, zero external deps)
├── Resources/                         # App icon assets (AppIcon.icns / AppIcon-1024.png)
├── Sources/
│   ├── ClipSnapEntry/main.swift       # Application entry point
│   └── ClipSnap/
│       ├── App/                       # App lifecycle, menu bar host, single-instance guard, DI container
│       ├── Contracts/                 # Strongly-typed service protocols
│       ├── Models/                    # Clipboard items, vector primitives, settings & permission models
│       ├── Core/                      # Native engine (pasteboard monitor, SQLite store, ScreenCaptureKit, global hotkeys, auto-paste)
│       ├── UI/
│       │   ├── ClipboardPanel/        # Floating HUD, dual-column image gallery, spacebar preview
│       │   ├── Capture/               # Fullscreen viewfinder overlay + inline frosted-glass annotation dock
│       │   ├── Editor/                # 12-tool standalone vector studio & Retina renderer
│       │   ├── Settings/              # Card-based general / shortcuts / permissions preferences
│       │   └── Common/                # Vibrancy components, HUD feedback & Luminous Atelier design system
│       └── Mocks/                     # Offline mock services for previews & testing (--mock)
├── Tests/ClipSnapVerify/main.swift    # Standalone verification suite (54 assertions)
├── scripts/
│   ├── build-app.sh                   # Native compile, sign, bundle & install script
│   └── package-dmg.sh                 # Universal (arm64 + x86_64) DMG packaging script
└── docs/                              # Product design spec, architecture docs & media assets
```

</details>

### Contributing

Bug reports and feature requests are welcome via [Issues](https://github.com/FlyingAngeryBird/ClipSnap/issues) (please include your macOS version, ClipSnap version, reproduction steps, and redact sensitive details in screenshots).

When opening a Pull Request, please describe the motivation, verification steps, and results—and include before/after screenshots with mock data for UI changes.

---

## License

Released under the [MIT License](LICENSE).
