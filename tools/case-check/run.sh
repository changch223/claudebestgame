#!/bin/bash
set -e
cd "$(dirname "$0")/../.."
OUT="${TMPDIR:-/tmp}/wil-case-check"
swiftc -O -swift-version 5 -o "$OUT" ClaudeBestGame/Domain/*.swift ClaudeBestGame/Game/DateKey.swift ClaudeBestGame/App/DebugFlags.swift tools/case-check/main.swift
"$OUT"
