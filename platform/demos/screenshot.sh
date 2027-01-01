#!/usr/bin/env bash
# usage: screenshot.sh URL OUTPUT.png
prof=$(mktemp -d); trap 'rm -rf "$prof"' EXIT
timeout 90 google-chrome --headless=new --disable-gpu --hide-scrollbars --user-data-dir="$prof" \
  --window-size=1400,1000 --virtual-time-budget=8000 --screenshot="$(realpath -m "$2")" "$1" >/dev/null 2>&1
ls -l "$2"
