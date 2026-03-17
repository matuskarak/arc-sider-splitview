#!/bin/bash
set -e

CYAN='\033[0;36m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

APP_DIR="$HOME/Applications/ArcSplitView.app"
EXT_DIR="$HOME/.config/arc-sider/sider-launcher"

echo -e "${CYAN}=== Arc Sider Split View — Uninstaller ===${NC}"
echo ""

if [[ -d "$APP_DIR" ]]; then
    rm -rf "$APP_DIR"
    echo -e "${GREEN}  Removed $APP_DIR${NC}"
else
    echo "  ArcSplitView.app not found (already removed)."
fi

if [[ -d "$EXT_DIR" ]]; then
    rm -rf "$EXT_DIR"
    echo -e "${GREEN}  Removed $EXT_DIR${NC}"
else
    echo "  Extension not found (already removed)."
fi

rm -f /tmp/arcsplitview.log

echo ""
echo -e "${YELLOW}Manual steps:${NC}"
echo "  1. Remove 'Sider Launcher for Arc' from arc://extensions"
echo "  2. Remove ArcSplitView from Accessibility permissions"
echo ""
echo -e "${GREEN}Uninstall complete.${NC}"
