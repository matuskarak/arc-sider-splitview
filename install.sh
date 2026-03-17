#!/bin/bash
set -e

# Arc Sider Split View — Installer
# Builds the native app + installs the Chrome extension for Arc browser

CYAN='\033[0;36m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_DIR="$HOME/Applications/ArcSplitView.app"
EXT_DIR="$HOME/.config/arc-sider/sider-launcher"

echo -e "${CYAN}=== Arc Sider Split View — Installer ===${NC}"
echo ""

# Check macOS
if [[ "$(uname)" != "Darwin" ]]; then
    echo -e "${RED}Error: This tool only works on macOS.${NC}"
    exit 1
fi

# Check Arc
if ! ls /Applications/Arc.app &>/dev/null; then
    echo -e "${RED}Error: Arc browser not found in /Applications.${NC}"
    exit 1
fi

# Check Sider extension
SIDER_ID="difoiogjjojoaoomphldepapgpbgkhkb"
echo -e "${CYAN}[1/4] Checking Sider extension...${NC}"
if ! find "$HOME/Library/Application Support/Arc/User Data" -path "*/$SIDER_ID/*" -name "manifest.json" 2>/dev/null | head -1 | grep -q .; then
    echo -e "${YELLOW}Warning: Sider extension not found. Make sure Sider is installed from the Chrome Web Store in Arc.${NC}"
    echo "  Install: https://chromewebstore.google.com/detail/sider/$SIDER_ID"
    read -p "Continue anyway? (y/n) " -n 1 -r; echo
    [[ ! $REPLY =~ ^[Yy]$ ]] && exit 1
else
    echo -e "${GREEN}  Sider extension found.${NC}"
fi

# Build native app
echo -e "${CYAN}[2/4] Building ArcSplitView.app...${NC}"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
cp "$SCRIPT_DIR/app/Info.plist" "$APP_DIR/Contents/Info.plist"

cc -o "$APP_DIR/Contents/MacOS/ArcSplitView" \
    "$SCRIPT_DIR/src/arcsplitview.m" \
    -framework ApplicationServices \
    -framework AppKit \
    -framework Carbon \
    -fobjc-arc

echo -e "${GREEN}  App built at $APP_DIR${NC}"

# Register URL scheme
echo -e "${CYAN}[3/4] Registering URL scheme...${NC}"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -R "$APP_DIR" 2>/dev/null || true
echo -e "${GREEN}  URL scheme 'arcsplitview://' registered.${NC}"

# Install Chrome extension
echo -e "${CYAN}[4/4] Installing Chrome extension...${NC}"
mkdir -p "$EXT_DIR"
cp "$SCRIPT_DIR/extension/manifest.json" "$EXT_DIR/"
cp "$SCRIPT_DIR/extension/background.js" "$EXT_DIR/"
cp "$SCRIPT_DIR/extension/content.js" "$EXT_DIR/"
cp "$SCRIPT_DIR/extension/content.css" "$EXT_DIR/"

# Generate simple icons if not present
if [[ ! -f "$EXT_DIR/icon16.png" ]]; then
    # Create minimal 1x1 PNG icons (transparent)
    for size in 16 48 128; do
        python3 -c "
import struct, zlib
def png(w,h):
    raw = b''
    for y in range(h):
        raw += b'\x00' + b'\x89\xb5\xff\xff' * w  # blue pixels
    def chunk(t,d):
        c = t+d
        return struct.pack('>I',len(d))+c+struct.pack('>I',zlib.crc32(c)&0xffffffff)
    return b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,6,0,0,0))+chunk(b'IDAT',zlib.compress(raw))+chunk(b'IEND',b'')
open('$EXT_DIR/icon${size}.png','wb').write(png($size,$size))
" 2>/dev/null || true
    done
    echo -e "${GREEN}  Extension icons generated.${NC}"
fi

echo -e "${GREEN}  Extension installed at $EXT_DIR${NC}"

echo ""
echo -e "${CYAN}=== Installation Complete ===${NC}"
echo ""
echo -e "${YELLOW}Manual steps required:${NC}"
echo ""
echo "  1. Grant Accessibility permission:"
echo "     System Settings > Privacy & Security > Accessibility"
echo "     Add: ~/Applications/ArcSplitView.app"
echo ""
echo "  2. Grant Automation permission (happens on first run):"
echo "     Allow ArcSplitView to control System Events when prompted."
echo ""
echo "  3. Load the extension in Arc:"
echo "     Open arc://extensions"
echo "     Enable Developer Mode (top right)"
echo "     Click 'Load unpacked' > select: $EXT_DIR"
echo ""
echo "  4. Make sure Sider extension is enabled in Arc."
echo ""
echo -e "${YELLOW}Usage:${NC} Click the Sider floating button on any page."
echo "  It will open Sider in Arc's Split View (right panel)."
echo ""
echo -e "${YELLOW}Note:${NC} If you reinstall/update, you must re-add ArcSplitView"
echo "  to Accessibility permissions (the binary hash changes)."
