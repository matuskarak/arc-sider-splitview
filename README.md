# Arc Sider Split View

Use [Sider AI](https://sider.ai) as a **side panel** in [Arc browser](https://arc.net) — just like in Chrome.

Arc doesn't support Chrome's `chrome.sidePanel` API natively, so Sider's side panel can't open the usual way. This project works around that by opening Sider in Arc's **Split View** instead.

## How It Works

1. You click Sider's floating button (or press your keyboard shortcut)
2. A Chrome extension intercepts the action
3. It triggers a native macOS app via **Chrome Native Messaging** (no permission dialogs!)
4. The app automates Arc's Command Bar to open Split View
5. Sider's panel loads in the right split
6. The split is resized to 70/30 (main content / Sider)

Click again (or press the shortcut again) to **close** the split view.

## Requirements

- **macOS** (uses native APIs — no Windows/Linux support)
- **Arc browser**
- **Sider extension** installed from [Chrome Web Store](https://chromewebstore.google.com/detail/sider/difoiogjjojoaoomphldepapgpbgkhkb)
- **Xcode Command Line Tools** (`xcode-select --install`)

## Install

```bash
git clone https://github.com/matuskarak/arc-sider-splitview.git
cd arc-sider-splitview
./install.sh
```

The installer will:
- Compile the native app (`~/Applications/ArcSplitView.app`)
- Install the Chrome extension (`~/.config/arc-sider/sider-launcher/`)
- Register the Native Messaging host for Arc
- Register the `arcsplitview://` URL scheme

### Manual Steps After Install

1. **Accessibility permission**: System Settings > Privacy & Security > Accessibility > add `ArcSplitView.app` (from `~/Applications/`)
2. **Load extension in Arc**: `arc://extensions` > Developer Mode > Load unpacked > select `~/.config/arc-sider/sider-launcher`
3. **Make sure Sider is enabled** in Arc

> ⚠️ **After every update/recompile**, you must **remove and re-add** ArcSplitView.app in Accessibility permissions (macOS checks binary hash).

## Usage

### Click to open
Click the **Sider floating button** on any page. Sider opens in a Split View panel on the right side. Click again to close.

### Keyboard shortcut (optional)

You can set a keyboard shortcut so that pressing it triggers both Sider **and** Split View at the same time:

1. **Set Sider's shortcut** in Sider's settings: `chrome-extension://difoiogjjojoaoomphldepapgpbgkhkb/options.html?section=shortcuts` → "Open Side Panel"
2. **Set the same shortcut in our extension**: Click the "Sider Launcher for Arc" extension icon in the toolbar → click **Record** → press your shortcut → done
3. Now press the shortcut on any page — Sider opens in Split View automatically

> **Tip:** Use a shortcut with a modifier key (e.g., `Cmd+Shift+S`, `Ctrl+Alt+S`). The shortcut must include at least one modifier (Cmd, Ctrl, or Alt).

## Architecture

```
extension/              Chrome extension
  manifest.json         Manifest V3
  background.js         Service worker — triggers native app via Native Messaging
  content.js            Content script — captures clicks/shortcuts
  content.css           (empty — no custom UI needed)
  popup.html            Extension popup — shortcut recording UI
  popup.js              Popup logic — records keyboard shortcut to chrome.storage
  native-host/
    split-view.sh       Native Messaging host script (stdio protocol)

src/
  arcsplitview.m        Native macOS app (Objective-C)
                        Uses CGEvent API for keyboard/mouse automation
                        Uses AXUIElement API for window inspection & resize

app/
  Info.plist            App bundle config with URL scheme

install.sh              Automated installer
uninstall.sh            Clean uninstaller
```

## How the Native App Works

The Objective-C app (`arcsplitview.m`) does the following when triggered:

1. Saves clipboard contents
2. Activates Arc browser
3. Opens Command Bar (`Cmd+T`)
4. Types "Add Right Split" via clipboard paste
5. Presses Enter to create the split
6. Pastes the Sider panel URL into the address bar
7. Presses Enter to load it (via `osascript` for reliability)
8. Waits for the page to load
9. Finds both split panels via macOS Accessibility API
10. Drags the divider to achieve a 70/30 ratio
11. Restores clipboard contents

## Troubleshooting

### Nothing happens when clicking Sider button
- Check that the "Sider Launcher for Arc" extension is loaded in `arc://extensions`
- Check browser console for `[sider-launcher]` logs
- Check service worker console in `arc://extensions` for native messaging errors

### ArcSplitView opens Split View but doesn't type anything
- **Accessibility permission** is likely missing or invalidated
- Go to System Settings > Accessibility > remove ArcSplitView.app > re-add it
- Check `/tmp/arcsplitview.log` — look for `AXIsProcessTrusted: NO`

### Split View opens but resize doesn't work
- The divider drag relies on pixel positions. Check `/tmp/arcsplitview.log` for debug output.
- Make sure the split has two visible panels before resize starts.

### After update/recompile, app stops working
- Every time the binary is recompiled, you must **re-add it to Accessibility** permissions (macOS checks the binary hash).
- Navigate to `~/Applications/` folder using Cmd+Shift+G in the file picker.

### Keyboard shortcut doesn't trigger Split View
- Make sure you recorded the shortcut in the extension popup (click extension icon → Record)
- The shortcut must match exactly what Sider uses (same modifier keys)
- Reload the page after setting the shortcut — content scripts need a fresh load

### "Extension context invalidated" error
- This is normal after Split View is created (Arc reloads the page context)
- The split view still opens successfully — this error can be ignored
- To trigger again, reload the page first

## Release Notes

### v1.2 — Native Messaging & Keyboard Shortcuts

**New features:**
- **No more permission dialog** — switched from URL scheme (`open arcsplitview://`) to Chrome Native Messaging. macOS no longer shows "wants to open ArcSplitView" prompt.
- **Keyboard shortcut support** — configure your Sider shortcut in the extension popup. Pressing the shortcut triggers both Sider and Split View simultaneously.
- **Extension popup UI** — new popup with shortcut recording interface (Record / Clear buttons with visual feedback).
- **Toggle support** — clicking Sider button or pressing shortcut when split is already open will close it.
- **Smart click detection** — ignores clicks on Sider's Quick Action menu, TTS player, and other internal UI. Only the floating button triggers Split View.

**Improvements:**
- **Faster workflow** — reduced all delays by ~40% for snappier split view creation
- **Improved resize** — mouse cursor now moves to divider position before clicking (more reliable drag)
- **Clipboard preservation** — saves and restores clipboard contents during automation
- **Better error handling** — `safeSendMessage()` handles extension context invalidation gracefully
- **Debounce reduced** — from 5s to 2s for quicker re-triggers

**Technical changes:**
- Chrome Native Messaging host (`com.arcsider.splitview`) with stdio protocol
- `sendNativeMessage` (one-shot) instead of `connectNative` (avoids "Native host has exited" error)
- Native host launches app via `open arcsplitview://trigger` (LaunchServices gives proper Accessibility context)
- Address bar Enter key via `osascript` (more reliable than CGEvent in this context)
- `chrome.storage.sync` for persisting keyboard shortcut across sessions

### v1.0 — Initial Release

- Basic Sider-in-Split-View via floating button click
- URL scheme trigger (`arcsplitview://`)
- 70/30 resize via mouse drag

## Uninstall

```bash
./uninstall.sh
```

Then manually:
1. Remove "Sider Launcher for Arc" from `arc://extensions`
2. Remove ArcSplitView from Accessibility permissions

## License

MIT
