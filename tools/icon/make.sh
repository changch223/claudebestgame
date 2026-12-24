#!/bin/bash
# 使い方: tools/icon/make.sh 出力先
set -e
cd "$(dirname "$0")"; OUT="$1"; mkdir -p "$OUT"; python3 make.py "$OUT"
for f in "$OUT"/*.html; do
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --disable-gpu --hide-scrollbars --user-data-dir="$OUT/p-$(basename "$f" .html)" --window-size=1024,1024 --screenshot="${f%.html}.png" "file://$f" 2>/dev/null &
done; wait
