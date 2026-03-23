#!/bin/bash
# Native messaging host: triggers Arc Split View
# Protocol: Chrome Native Messaging (4-byte length prefix + JSON)
#
# Uses "open" with URL scheme to launch ArcSplitView.app via LaunchServices.
# When called from a shell script (not from a website), macOS does NOT show
# the "wants to open" permission dialog.

read_message() {
  local len_bytes
  len_bytes=$(dd bs=4 count=1 2>/dev/null | od -An -td4 | tr -d ' ')
  [ -z "$len_bytes" ] || [ "$len_bytes" -le 0 ] && exit 0
  dd bs="$len_bytes" count=1 2>/dev/null
}

send_message() {
  local msg="$1"
  local len=${#msg}
  printf "$(printf '\\x%02x\\x%02x\\x%02x\\x%02x' $((len & 0xFF)) $(((len >> 8) & 0xFF)) $(((len >> 16) & 0xFF)) $(((len >> 24) & 0xFF)))"
  printf '%s' "$msg"
}

MSG=$(read_message)
echo "$(date): Received: $MSG" >> /tmp/arcsplitview.log

# Launch via URL scheme — this triggers LaunchServices properly
# and the app gets its own Accessibility context
open "arcsplitview://trigger" 2>>/tmp/arcsplitview.log

RESULT=$?
echo "$(date): open URL scheme exit code: $RESULT" >> /tmp/arcsplitview.log

if [ $RESULT -eq 0 ]; then
  send_message '{"status":"ok"}'
else
  send_message '{"status":"error","code":'$RESULT'}'
fi
