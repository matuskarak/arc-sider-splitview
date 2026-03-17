# Arc Sider Split View

Use [Sider AI](https://sider.ai) as a **side panel** in [Arc browser](https://arc.net) — just like in Chrome.

Arc doesn't support Chrome's `chrome.sidePanel` API natively, so Sider's side panel can't open the usual way. This project works around that by opening Sider in Arc's **Split View** instead.

## How It Works

1. You click Sider's floating button on any page
2. A small Chrome extension intercepts the click
3. It triggers a native macOS app via a URL scheme (`arcsplitview://`)
4. The app automates Arc's Command Bar to open Split View
5. Sider's panel loads in the right split
6. The split is resized to 70/30 (main content / Sider)

## Requirements

- **macOS** (uses native APIs — no Windows/Linux support)
- **Arc browser**
- **Sider extension** installed from [Chrome Web Store](https://chromewebstore.google.com/detail/sider/difoiogjjojoaoomphldepapgpbgkhkb)
- **Xcode Command Line Tools** (`xcode-select --install`)

## Install

```bash
git clone https://github.com/YOUR_USERNAME/arc-sider-splitview.git
cd arc-sider-splitview
./install.sh
```

The installer will:
- Compile the native app (`~/Applications/ArcSplitView.app`)
- Install the Chrome extension (`~/.config/arc-sider/sider-launcher/`)
- Register the `arcsplitview://` URL scheme

### Manual Steps After Install

1. **Accessibility permission**: System Settings > Privacy & Security > Accessibility > add `ArcSplitView.app`
2. **Automation permission**: Allow when prompted on first run
3. **Load extension in Arc**: `arc://extensions` > Developer Mode > Load unpacked > select `~/.config/arc-sider/sider-launcher`
4. **Make sure Sider is enabled** in Arc

## Usage

Click the **Sider floating button** on any page. Sider opens in a Split View panel on the right side.

Click again to close the split view.

## Architecture

```
extension/          Chrome extension (intercepts Sider button)
  manifest.json     Manifest V3
  background.js     Service worker — toggles split view
  content.js        Content script — captures clicks on Sider's button
  content.css       (empty — no custom UI needed)

src/
  arcsplitview.m    Native macOS app (Objective-C)
                    Uses CGEvent API for keyboard/mouse automation
                    Uses AXUIElement API for window inspection

app/
  Info.plist        App bundle config with URL scheme

install.sh          Automated installer
uninstall.sh        Clean uninstaller
```

## How the Native App Works

The Objective-C app (`arcsplitview.m`) does the following when triggered:

1. Activates Arc browser
2. Opens Command Bar (`Cmd+T`)
3. Types "Add Right Split" via clipboard paste
4. Presses Enter to create the split
5. Pastes the Sider panel URL into the address bar
6. Presses Enter to load it (via `osascript` for reliability)
7. Waits for the page to load
8. Finds both split panels via macOS Accessibility API
9. Drags the divider to achieve a 70/30 ratio

## Troubleshooting

### Nothing happens when clicking Sider button
- Check that the "Sider Launcher for Arc" extension is loaded in `arc://extensions`
- Check browser console for `[sider-launcher]` logs

### "Allow ArcSplitView to control..." dialog doesn't appear
- Remove and re-add ArcSplitView from Accessibility permissions
- Run `tccutil reset AppleEvents com.arcsider.splitview2` in Terminal, then try again

### Split View opens but resize doesn't work
- The divider drag relies on precise pixel positions. If your screen resolution or Arc sidebar width differs, the resize may miss the divider.
- Check `/tmp/arcsplitview.log` for debug output.

### After reinstall/update, app stops working
- Every time the binary is recompiled, you must **re-add it to Accessibility** permissions (macOS checks the binary hash).

## Uninstall

```bash
./uninstall.sh
```

Then manually:
1. Remove "Sider Launcher for Arc" from `arc://extensions`
2. Remove ArcSplitView from Accessibility permissions

## License

MIT
