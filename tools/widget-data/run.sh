#!/bin/bash
set -e
cd "$(dirname "$0")/../.."
OUT="${TMPDIR:-/tmp}/wil-widget-data"
swiftc -O -swift-version 5 -o "$OUT" ClaudeBestGame/Domain/*.swift ClaudeBestGame/Game/DateKey.swift ClaudeBestGame/App/DebugFlags.swift tools/widget-data/main.swift
"$OUT"
