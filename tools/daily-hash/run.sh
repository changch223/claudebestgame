#!/bin/bash
# Domain をそのまま macOS のコマンドラインでビルドして実行する
set -e
cd "$(dirname "$0")/../.."
OUT="${TMPDIR:-/tmp}/wil-daily-hash"
swiftc -O -swift-version 5 -o "$OUT" ClaudeBestGame/Domain/*.swift ClaudeBestGame/Game/DateKey.swift ClaudeBestGame/App/DebugFlags.swift tools/daily-hash/main.swift
"$OUT" "${1:-365}"
