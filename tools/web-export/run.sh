#!/bin/bash
# Domain を macOS のコマンドラインでビルドして、Web 版のデータを docs/ に書き出し、検査する
set -e
cd "$(dirname "$0")/../.."
OUT="${TMPDIR:-/tmp}/wil-web-export"
swiftc -O -swift-version 5 -o "$OUT" ClaudeBestGame/Domain/*.swift ClaudeBestGame/Game/DateKey.swift ClaudeBestGame/App/DebugFlags.swift tools/web-export/main.swift
"$OUT" docs "${1:-400}"
python3 -I tools/web-export/check.py docs "${1:-400}"
