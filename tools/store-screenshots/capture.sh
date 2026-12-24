#!/bin/bash
# ストア用の素材を撮る。使い方: capture.sh <シミュレータID> <Debugビルドの.app>（6.9インチの端末。起動済みであること）
set -e
cd "$(dirname "$0")"; U=$1; ID=CHIA.ClaudeBestGame
xcrun simctl install "$U" "$2"
xcrun simctl status_bar "$U" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl ui "$U" appearance light
shot() {
  [ -n "$ONLY" ] && [[ ! "$1/$2" =~ $ONLY ]] && return 0 # 言語 ファイル名 秒 引数...
  local l=$1 n=$2 t=$3; shift 3
  local loc=ja_JP; [ "$l" = en ] && loc=en_US
  xcrun simctl terminate "$U" $ID 2>/dev/null || true
  xcrun simctl launch "$U" $ID -AppleLanguages "($l)" -AppleLocale $loc -UITestInMemory YES -UITestUnlockAll YES -UITestPurchased YES "$@" >/dev/null
  sleep $((t * ${SLOW:-1})); mkdir -p raw/$l; xcrun simctl io "$U" screenshot raw/$l/$n.png >/dev/null 2>&1; echo "$l/$n"
}
for l in ja en; do
  N=ハルカ,ケンタ,モモ; [ $l = en ] && N=Emma,Noah,Lily
  shot $l 01-board 5 -UITestScreen case:2-1 -UITestPlay expose
  shot $l 02-choice 5 -UITestScreen case:1-2 -UITestPlay choice
  shot $l 03-result 9 -UITestScreen case:1-2 -UITestPlay solve
  shot $l 04-culprit 9 -UITestScreen case:3-1 -UITestPlay culprit
  shot $l 05-maker 5 -UITestScreen "maker:$N"
  shot $l 06-home 5 -UITestSeedStreak 7
done
xcrun simctl terminate "$U" $ID || true
