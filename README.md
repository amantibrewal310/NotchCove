<p align="center">
  <img src="docs/logo.png" width="128" height="128" alt="NotchCove icon">
</p>

<h1 align="center">NotchCove</h1>

<p align="center">A lightweight, blazing-fast macOS companion that turns your notch into a sheltered harbor for your active files and tools.</p>

<p align="center">
  <img src="docs/media/notchcove-0.1.11.gif" width="720" alt="NotchCove 0.1.11: the shelf opens only when you mean it">
  <br><sub>🔊 <a href="https://github.com/amantibrewal310/NotchCove/releases/download/v0.1.11/notchcove-0.1.11.mp4">Full-quality video with sound (MP4)</a>. Music: Sascha Ende, ende.app (CC BY 4.0)</sub>
</p>

Built with a **Rust core engine** for high-performance file management and temporary staging, paired with a **Swift/SwiftUI native shell** for 120Hz ProMotion spring animations and frosted glass materials.

---

## ✨ Features (Phase 1: The Drop Bar Shelf & AirDrop Integration)

- **Lives in the notch**
  - Sits flush with the MacBook camera notch (`NSScreen.safeAreaInsets`). On external or non-notched displays there's no notch to blend into, so it stays out of sight: a small tab at the top centre of the menu bar while items are waiting, nothing when the shelf is empty. Hover there and the shelf drops down. Prefer a black notch in the menu bar? Turn on *Always Show Virtual Notch*.
  - Hover the notch to peek, click it to keep it open until you click elsewhere, or press **⌃⌥C** from anywhere.
- **Drag in, like Dropzone's Drop Bar**
  - The shelf opens with a drop zone when a file drag heads for the notch, well before the top edge (pushing into it triggers Mission Control). Drags that pass along the top of the screen, say onto browser tabs, leave it closed. Turn away or release elsewhere and it closes itself. Want it for every drag? *Open Shelf While Dragging → As Soon as a Drag Starts*.
  - Hover opens it only when the pointer rests on the notch, not while sliding along the menu bar, and never while another app's menu or Mission Control is open.
  - Only real drag sessions trigger it. Moving windows or selecting text near the top of the screen does not.
  - Files dropped together stay together as a **stack**. Double-click a stack to open it, or right-click and choose *Split Stack*.
  - Accepts more than files: **promised files** (Mail, Photos, Safari), **images** from browsers, **links** (saved as `.webloc`), and **text** (saved as `.txt`). ⌘V pastes the clipboard onto the shelf.
- **AirDrop Integration**
  - **Dedicated AirDrop Target Card**: Pinned directly on the shelf trailing edge. Drop files from Finder directly onto it to AirDrop them immediately without cluttering the shelf.
  - **Shelf-to-AirDrop**: Drag cards already staged on the shelf directly onto the AirDrop target card to dispatch them via AirDrop. Your staged items are preserved on the shelf.
  - **Dual Drop Zones**: During active drags, the shelf presents dual drop zones: *Stash* on the left and *AirDrop* on the right with responsive haptic feedback.
  - **One-Click Sharing & Keyboard Shortcut**: Click the AirDrop shelf card or header button, or press **⇧⌘R** to AirDrop selected (or all) items instantly.
  - Toggle anytime via *Settings → Show AirDrop Target on Shelf*.
- **Hand files to a coding agent**
  - An **agent card** sits beside AirDrop. Drop files on it, or drag shelf cards onto it, and their paths are pasted into the front window of your terminal, ready for the agent already running there (Claude Code attaches screenshots pasted this way). Nothing is sent until you press Return, so you can add a few words first. Click the card, or press **⇧⌘A**, to hand over the selection (or everything).
  - Pasting takes Accessibility permission, asked for the first time. Without it, the paths are left on the clipboard and the terminal is brought forward, so ⌘V finishes the job. Your clipboard is restored after the paste.
  - Prefer a fresh session? Set *Settings → Agent Handoff → Start New Session*, or right-click → *Open in New … Session*. Your agent opens in a new terminal window with the paths in its first prompt, which you can reword in *Settings → Edit Agent Prompt…*. If the terminal has no window open, a new session starts anyway.
  - Drop a single folder and a new session simply starts in that folder. With several files it starts in the deepest folder they share.
  - Agents: **Claude Code**, **Codex**, **Pi**, **OpenCode** (*Settings → Agent*). Terminals: **Ghostty**, **iTerm**, **Terminal**, **WezTerm**, **kitty**, **Alacritty**; only installed ones are listed, and an installed third-party terminal is picked by default (*Settings → Agent Terminal*).
  - It runs your own CLI through your login shell, so your PATH (nvm, Homebrew) and sign-ins apply. No API keys, no network, no Automation prompt. When the agent exits, the window stays open as a normal shell.
  - Hide it with *Settings → Show Agent Target on Shelf*.
- **Drag out**
  - Drag a file, a stack, a multi-selection, or everything at once (the stack icon in the header) into Finder, Slack, Mail, or a browser upload.
  - Your files are **copied** by default and never moved by accident. Hold **⌘** while dragging to move them instead. Files NotchCove made itself (snippets, links, received images) can move out on a same-disk drop, so no stray copy stays in the Cove Inbox.
  - The shelf moves out of the way while you drag, so you can drop onto whatever is underneath.
  - Dropped items leave the shelf. Turn on *Keep Items After Dragging Out* in the settings to keep them.
- **Quick actions** (right-click, or with the keyboard while the shelf is focused)
  - Quick Look (Space), Open (⏎), Open With, Reveal in Finder (⌘R), Share, AirDrop (⇧⌘R), Compress to zip, Copy (⌘C), Copy Path, Remove (⌫).
  - Select with click, ⌘-click, ⇧-click, ⌘A, or ← →. Esc closes.
  - The trash icon in the header clears the whole shelf.
- **Persistent**: the shelf survives restarts. Entries whose files have been deleted are pruned. Files NotchCove creates itself (snippets, links, archives, received images) live in `~/Library/Application Support/NotchCove/Inbox` and are cleaned up, folders included, when they leave the shelf: removed, cleared, expired, or dragged out. Your own files are never deleted.
- **Auto-clear**: items leave the shelf after **12 hours** by default (choose 1 hour, 1 day, 7 days or never). Your files stay where they are; only NotchCove's own inbox files (snippets, links, archives, received images) are deleted. No polling: one timer is armed for the next expiry, plus a check at launch and on wake.
- **Screenshots to the shelf** (off by default): new screenshots appear on the shelf, which pops open for a moment. Choose *Add to Shelf, Keep Saved File* (the screenshot is still saved where macOS puts it) or *Move to Shelf Only* (keeps the Desktop clean; the file lives in the Cove Inbox and is cleared with the shelf unless you drag it out). Watches only the screenshot folder, with no polling. Tip: turn off *Show Floating Thumbnail* in the ⌘⇧5 options so screenshots are saved, and reach the shelf, instantly.
- **Full-screen friendly**: in full-screen apps the notch drops the item count beside it, so nothing sticks out of the black top strip. On external displays the virtual notch (or its tab) stays on your desktops only: it slides in and out with the desktop when you switch Spaces and never covers a full-screen app. Hovering the top edge, dragging files in and ⌃⌥C still open the shelf there.
- **Item count beside the notch** while it's closed; turn off *Show Item Count Beside Notch* for a plain black notch.
- **Removing items** plays a small poof over the card, like Dropzone.
- **Launch at Login** from the settings menu.
- **Themes**: *Lantern* (warm amber, the default), *Graphite* (system blue) or *Signal* (vivid pink). The shelf stays black in all three.
- **Settings** (menu bar icon, the gear in the shelf header, or right-click the shelf): *Open Shelf While Dragging*, *Theme*, *Shelf Size* (Compact / Regular / Large), *Auto-Clear Items*, *Screenshots*, *Show Item Count Beside Notch*, *Always Show Virtual Notch*, *Show AirDrop Target on Shelf*, *Show Agent Target on Shelf*, *Agent*, *Agent Terminal*, *Agent Handoff*, *Edit Agent Prompt…*, *Keep Items After Dragging Out*, *Hide Menu Bar Icon*, *Launch at Login*, *Open Cove Inbox Folder*.
  With the icon hidden, open NotchCove again (Spotlight or Finder) to bring it back.
  To preview the external-display look on a MacBook: `defaults write com.notchcove.app ForceVirtualNotch -bool YES`.
- **Lightweight**: ~0% CPU at idle and while the pointer moves, ~0.5% during mouse drags, ~15–30 MB of memory, and a ~900 KB app bundle.
  Hover uses a tracking area on the notch window (or, while the virtual notch is tucked away or hidden in full screen, on an invisible window over the same spot), not a system-wide move monitor, and drags are sampled only while the button is down.
- **No permissions needed**: no Accessibility or Screen Recording prompts. Mouse monitoring and the Carbon hotkey work without them.

---

## 🏗️ Architecture

```
NotchCove/
├── core/                         # [Rust Engine]
│   ├── src/lib.rs                # C-ABI export boundaries
│   ├── src/shelf.rs              # Shelf model: stacks, persistence, inbox ownership
│   ├── src/actions.rs            # File actions (zip via ditto)
│   └── Cargo.toml                # Compiles into staticlib (libcove_core.a)
│
├── app/                          # [Swift / SwiftUI Shell]
│   ├── Sources/NotchCove/
│   │   ├── main.swift            # App entry point
│   │   ├── AppDelegate.swift     # Menu bar status item & app lifecycle
│   │   ├── NotchWindow.swift     # Panel, drop destination, open/close state machine
│   │   ├── NotchGeometry.swift   # Physical & virtual notch geometry
│   │   ├── FullScreen.swift      # Full-screen detection & desktop-only Spaces for the virtual notch
│   │   ├── ShelfView.swift       # SwiftUI shelf UI & animations
│   │   ├── DropIngest.swift      # Files, promises, images, links, text → shelf, AirDrop & agent
│   │   ├── DragOut.swift         # Drag source, card mouse handling, internal card drags
│   │   ├── ItemActions.swift     # Quick Look, context-menu actions, AirDrop service delegate
│   │   ├── AgentHandoff.swift    # Pastes into the open terminal, or opens Claude Code / Codex / Pi / OpenCode
│   │   ├── Thumbnails.swift      # Quick Look thumbnails
│   │   ├── HotKey.swift          # Global ⌃⌥C shortcut (Carbon)
│   │   └── RustBridge.swift      # Swift wrapper over Rust C-ABI
│   └── Sources/CCoveCore/        # C header & modulemap for Swift interop
│
├── scripts/
│   ├── build.sh                  # One-command compile (Rust + Swift -> .app)
│   └── run.sh                    # Build and launch NotchCove
└── build/                        # Output folder containing NotchCove.app
```

---

## 📥 Install

Apple Silicon Macs, macOS 14 (Sonoma) or newer:

```bash
brew install --cask amantibrewal310/tap/notchcove
```

Update with `brew update && brew upgrade --cask notchcove` (`brew update` fetches the latest cask, so a new release shows up right away); remove with `brew uninstall --cask notchcove` (add `--zap` to also delete the shelf's data).

---

## 🚀 Getting Started

### Prerequisites
- macOS 14.0 (Sonoma) or newer
- Apple Command Line Tools (`swift` compiler)
- Rust toolchain: `brew install rustup && rustup default stable` (the build script also finds Homebrew's keg-only `rustup`)

### Build & Run
To compile both the Rust engine and Swift app, and assemble `NotchCove.app`:

```bash
# Build the application
./scripts/build.sh

# Run NotchCove
./scripts/run.sh

# Rust core tests
(cd core && cargo test)
```

### Releasing
Bump `VERSION`, commit and push, then run `./scripts/release.sh`. It tags the version, uploads `dist/NotchCove-<version>.zip` to a GitHub release, and updates the cask in [amantibrewal310/homebrew-tap](https://github.com/amantibrewal310/homebrew-tap). `./scripts/package.sh` builds the zip alone.

---

## 🗺️ Roadmap

- [x] **Phase 1**: Drop Bar shelf (stacks, drag in/out, promises, quick actions, persistence) & physical/virtual notch geometry
- [ ] **Phase 2**: Media Player HUD (Spotify / Apple Music now-playing controls with waveform visualizer)
- [ ] **Phase 3**: System glanceables (Volume & brightness pill HUD replacer, battery charging alert)
- [ ] **Phase 4**: ~~AirDrop target integration~~ (done) & quick format conversion (PNG -> WebP, Zip stash)
