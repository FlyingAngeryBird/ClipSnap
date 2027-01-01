<div align="center">

<img src="Resources/AppIcon-1024.png" width="104" height="104" alt="ClipSnap App Icon" />

# ClipSnap

<p>
  <a href="README.md">简体中文</a> &nbsp;|&nbsp; <strong>English</strong>
</p>

**A fast, practical, 2.9 MB native macOS clipboard manager + screenshot annotator**

Never lose what you copied · Capture, annotate, and press Enter to paste · Re-edit any past image in one keystroke

[![Release](https://img.shields.io/github/v/release/FlyingAngeryBird/ClipSnap?style=flat-square&color=0A84FF)](https://github.com/FlyingAngeryBird/ClipSnap/releases/latest)
[![macOS](https://img.shields.io/badge/macOS-14.0%2B-000000?style=flat-square&logo=apple&logoColor=white)](#installation--first-launch)
[![Architecture](https://img.shields.io/badge/Apple%20Silicon%20%7C%20Intel-Universal-555555?style=flat-square)](#installation--first-launch)
[![Size](https://img.shields.io/badge/DMG-2.9%20MB-34C759?style=flat-square)](https://github.com/FlyingAngeryBird/ClipSnap/releases/latest)
[![Dependencies](https://img.shields.io/badge/Pure%20Swift-Zero%20Dependencies-F05138?style=flat-square)](Package.swift)
[![License](https://img.shields.io/github/license/FlyingAngeryBird/ClipSnap?style=flat-square)](LICENSE)

<p>
  <a href="https://github.com/FlyingAngeryBird/ClipSnap/releases/download/v0.2.0/ClipSnap-0.2.0-macOS.dmg"><strong>Download for Mac v0.2.0 (2.9 MB)</strong></a>
  &nbsp;·&nbsp;
  <a href="#why-this-clipboard-is-actually-great">Why This Clipboard</a>
  &nbsp;·&nbsp;
  <a href="#screenshot--annotate-in-one-flow">Capture & Annotate</a>
  &nbsp;·&nbsp;
  <a href="#built-to-stay-tiny--lightweight">Lightweight</a>
  &nbsp;·&nbsp;
  <a href="#installation--first-launch">Install</a>
</p>

<br />

<img src="docs/media/ClipSnap.png" alt="ClipSnap clipboard history and screenshot annotation" width="100%" />

</div>

---

## 16-Second Walkthrough

> Click the GIF to watch the 1080p video ([Download MP4](https://github.com/FlyingAngeryBird/ClipSnap/raw/refs/heads/main/docs/media/ClipSnap.mp4)).

[![ClipSnap 16-second demo](docs/media/ClipSnap.gif)](docs/media/ClipSnap.mp4)

---

## Why This Clipboard Is Actually Great

macOS only remembers one copied item at a time, and most clipboard managers dump everything into a plain, hard-to-scan list. ClipSnap fixes the everyday annoyances directly:

| Everyday Annoyance | How ClipSnap Solves It |
| :--- | :--- |
| **Copy something new, lose the old one** | Automatically keeps text, code, screenshots, images, and files—up to 500 items by default (configurable to 1,000). Pin frequently used snippets with <kbd>⌘</kbd>+<kbd>P</kbd> so they stay put even when you clear history. |
| **Hard to find the exact clip you want** | Press <kbd>⌥</kbd>+<kbd>V</kbd> and start typing right away—**search by content or by source app name** (e.g. Chrome, Xcode, Slack). Every card shows its **real source app icon** so you can spot it at a glance. |
| **Extra steps to switch back and hit ⌘V** | Click any item—or hit <kbd>⌘</kbd>+<kbd>1</kbd>–<kbd>9</kbd>—to **paste straight back into your previous app**. Also supports **plain-text paste** to strip unwanted web formatting. |
| **Copying and pasting multiple items in a row** | Click the pin-window button at the top to keep the panel floating on screen while you paste several items back-to-back. |
| **Colors, links, code, and images jumbled together** | Automatically formats each type: `#0A84FF` shows a **live color swatch**, URLs highlight their **domain**, code renders in a **monospace block**, and images live in a **2-column gallery** with instant <kbd>Space</kbd> preview. |
| **Need to mark up or redact an older screenshot** | **Unlike ordinary clipboard tools that only store images, press <kbd>E</kbd> on any image in history to add arrows, text, mosaic blur, or crop it immediately**—no need to re-capture or open another editor. |

![Dark mode clipboard history and light mode 2-column image gallery](docs/media/History.png)

---

## Screenshot & Annotate in One Flow

No need to install a separate screenshot app alongside your clipboard manager:

1. **Press <kbd>⌥</kbd>+<kbd>A</kbd>, drag, and annotate on the spot**  
   Release the mouse to pop up the inline toolbar with single-key shortcuts: Arrow (<kbd>A</kbd>), Rectangle (<kbd>R</kbd>), Ellipse (<kbd>O</kbd>), Numbered Steps 1/2/3 (<kbd>N</kbd>), Highlighter (<kbd>H</kbd>), Text (<kbd>T</kbd>), Mosaic/Blur (<kbd>M</kbd>), and more.
2. **Hit <kbd>Enter</kbd> to paste straight into your chat or doc**  
   Press <kbd>Enter</kbd> to paste directly into the active window, <kbd>⌘</kbd>+<kbd>C</kbd> to copy, or <kbd>⌘</kbd>+<kbd>S</kbd> to save as PNG. Every capture is **automatically saved to clipboard history** for reuse later.
3. **Pop into the 12-tool standalone editor anytime**  
   When you need cropping, canvas zoom, or edits on an older screenshot, open the standalone vector editor with full undo/redo and crisp Retina export.

![Area capture selection with inline annotation toolbar](docs/media/Capture.png)

![Re-editing a past screenshot in the standalone editor](docs/media/Editor.png)

<details>
<summary><strong>View All 9 Screenshots</strong></summary>

<br />

| Clipboard Panel | Capture & Annotation | Gallery, Preview & Settings |
| :--- | :--- | :--- |
| [Clipboard History](docs/media/screenshots/history.png) | [Region Selection](docs/media/screenshots/selection.png) | [2-Column Gallery](docs/media/screenshots/gallery.png) |
| [Instant Search](docs/media/screenshots/search.png) | [Inline Annotation](docs/media/screenshots/annotate.png) | [Spacebar Preview](docs/media/screenshots/preview.png) |
| [Dark Mode](docs/media/screenshots/dark.png) | [Standalone Editor](docs/media/screenshots/editor.png) | [Preferences & Permissions](docs/media/screenshots/settings.png) |

</details>

---

## Built to Stay Tiny & Lightweight

Many desktop utilities bundle Electron, turning a simple helper into a 150–300 MB download that sits on hundreds of megabytes of RAM. ClipSnap takes the opposite approach:

- **Only 2.9 MB Universal DMG**: One tiny download runs natively on both Apple Silicon and Intel Macs.
- **Pure Swift, Zero Third-Party Dependencies**: Built directly on native macOS frameworks (AppKit, SwiftUI, ScreenCaptureKit, SQLite)—no webview wrapper, instant open and close.
- **Barely Noticeable in the Background**: Automatically releases idle memory after the panel closes, so it can live in your menu bar all day without slowing down your Mac.
- **100% Local & Private**: Everything is stored in a local SQLite database—no account, no cloud sync, no telemetry. Sensitive/concealed clipboard items from password managers are ignored by default.

---

## Installation & First Launch

**Requirements**: macOS 14.0 or later (Apple Silicon & Intel Universal).

### Option 1: Direct Download (Recommended)

1. Download [`ClipSnap-0.2.0-macOS.dmg`](https://github.com/FlyingAngeryBird/ClipSnap/releases/download/v0.2.0/ClipSnap-0.2.0-macOS.dmg) (or visit [Releases](https://github.com/FlyingAngeryBird/ClipSnap/releases/latest)).
2. Open the DMG and drag **ClipSnap** to **Applications**.
3. Launch **ClipSnap**—once the menu bar icon appears, it's ready.

<details>
<summary><strong>Verify SHA-256 Checksum (Optional)</strong></summary>

```bash
shasum -a 256 ClipSnap-0.2.0-macOS.dmg
# e372879ee1e1c118d2c8683ebc13b662ff0501c0b38ee5310764b07838bb5c42
```

</details>

<a id="ai-install"></a>

<details>
<summary><strong>Option 2: Let a Local AI Assistant Download & Verify It</strong></summary>

Send this prompt to a local AI assistant with terminal access (Codex, Claude Code, Antigravity, etc.):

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
> Release `v0.2.0` is ad-hoc signed and not yet notarized with Apple. If macOS says the developer cannot be verified, confirm the file came from this repo's [Releases page](https://github.com/FlyingAngeryBird/ClipSnap/releases/tag/v0.2.0), then follow [Apple's guide](https://support.apple.com/en-us/102445) under **System Settings → Privacy & Security → Open Anyway**.

### Permissions (Optional, Requested Only When Needed)

| Feature | Permission Needed | Notes |
| :--- | :--- | :--- |
| Clipboard history, search & manual paste | **None** | Works right away |
| Auto-paste selected item into previous window | **Accessibility** | Saves pressing <kbd>⌘</kbd>+<kbd>V</kbd> manually |
| Area screenshot & annotation | **Screen Recording** | Restart ClipSnap after granting |

---

## Keyboard Shortcuts

| Action | Shortcut | Notes |
| :--- | :--- | :--- |
| Open / close clipboard history | <kbd>⌥</kbd> + <kbd>V</kbd> | Presets: <kbd>⇧</kbd><kbd>⌘</kbd><kbd>V</kbd> or <kbd>⌃</kbd><kbd>⌥</kbd><kbd>V</kbd> |
| Area screenshot | <kbd>⌥</kbd> + <kbd>A</kbd> | Presets: <kbd>⇧</kbd><kbd>⌘</kbd><kbd>X</kbd> or <kbd>⌥</kbd><kbd>S</kbd> |
| Quick-paste item 1 – 9 | <kbd>⌘</kbd> + <kbd>1</kbd> … <kbd>9</kbd> | Instant selection |
| Preview image / long text | <kbd>Space</kbd> | Press <kbd>Space</kbd> or <kbd>Esc</kbd> to close |
| Edit image from history | <kbd>E</kbd> | Opens standalone vector editor |
| Pin / unpin item | <kbd>⌘</kbd> + <kbd>P</kbd> | Kept when clearing unpinned items |
| Delete selected item | <kbd>⌘</kbd> + <kbd>⌫</kbd> | — |
| Switch category | <kbd>Tab</kbd> | All / Text / Images / Pinned |
| Paste / copy / save capture | <kbd>Enter</kbd> / <kbd>⌘</kbd><kbd>C</kbd> / <kbd>⌘</kbd><kbd>S</kbd> | After dragging a selection |

<details>
<summary><strong>12 Annotation Tool Single-Key Shortcuts</strong></summary>

<br />

| Key | Tool | Key | Tool |
| :--- | :--- | :--- | :--- |
| <kbd>V</kbd> | Select / Move | <kbd>H</kbd> | Highlighter |
| <kbd>R</kbd> | Rectangle | <kbd>N</kbd> | Numbered Step (1, 2, 3) |
| <kbd>O</kbd> | Ellipse | <kbd>S</kbd> | Symbol Stamp |
| <kbd>A</kbd> | Arrow | <kbd>T</kbd> | Text |
| <kbd>L</kbd> | Line | <kbd>M</kbd> | Mosaic / Blur |
| <kbd>P</kbd> | Pen | <kbd>C</kbd> | Crop |

Undo / Redo: <kbd>⌘</kbd>+<kbd>Z</kbd> / <kbd>⇧</kbd><kbd>⌘</kbd><kbd>Z</kbd>

</details>

---

<details>
<summary><strong>Developers: Build from Source & Project Layout</strong></summary>

Requires macOS 14.0+ and Swift 5.10 toolchain (no Xcode project needed):

```bash
git clone https://github.com/FlyingAngeryBird/ClipSnap.git
cd ClipSnap

swift run ClipSnapVerify          # Run 54 built-in assertions
./scripts/build-app.sh            # Build build/ClipSnap.app
./scripts/build-app.sh --install  # Build and install to /Applications
./scripts/package-dmg.sh          # Build Universal DMG (Apple Silicon + Intel)
```

> Launch with `--mock` to preview the UI with sample data.

```text
ClipSnap
├── Package.swift                      # SwiftPM manifest (zero external dependencies)
├── Resources/                         # App icon assets
├── Sources/
│   ├── ClipSnapEntry/main.swift       # Entry point
│   └── ClipSnap/
│       ├── App/                       # Lifecycle, menu bar host, single-instance guard
│       ├── Contracts/                 # Service protocols
│       ├── Models/                    # Clipboard items, annotation primitives, settings & permissions
│       ├── Core/                      # Pasteboard monitor, SQLite store, ScreenCaptureKit, global hotkeys, auto-paste
│       ├── UI/                        # Floating panel, capture overlay & toolbar, 12-tool editor, settings
│       └── Mocks/                     # Offline mock services (--mock)
├── Tests/ClipSnapVerify/main.swift    # Standalone verification suite (54 assertions)
├── scripts/                           # build-app.sh / package-dmg.sh
└── docs/                              # Docs & media assets
```

</details>

---

## Feedback & License

Bug reports, ideas, and pull requests are welcome via [Issues](https://github.com/FlyingAngeryBird/ClipSnap/issues).  
Licensed under the [MIT License](LICENSE).
