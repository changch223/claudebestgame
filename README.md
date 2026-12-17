# ウソつきは誰だ？ / Who's Lying?

> ルールはひとつ。**犯人だけが嘘をつく。**
> 証言と現場の証拠を見比べ、矛盾する2つを線で結べば事件解決。1件およそ60秒。

iPhone 向けの推理パズル。毎日1つ新しい事件が届き、本編「事件簿」では手作りの事件に挑める。
（旧名「白い嘘 — Loops of Truth」を v2.0 で全面リニューアル）

## 特徴
- **矛盾を線で結ぶ**：正しく結ぶと「虚偽」のスタンプが押される
- **今日の事件**：日付から決まる自動生成。全員が同じ事件に挑み、結果を絵文字で共有できる
- **必ず論理で解ける**：Solver が全事件の答えがちょうど1つであることを検証し、聞き込みを最小にしても当てずっぽうが要らないことも確かめる
- **事件簿**：第1章「ひとりの嘘」6事件（以降の章は順次）
- 完全オフライン・広告なし・データ収集なし。日本語／英語、ダークモード、Dynamic Type、VoiceOver 対応

## 構成
```
ClaudeBestGame/
  App/          エントリポイントと画面遷移
  Domain/       論理モデル（Claim, Solver, Validator, Judge, Deduction）とデイリー生成・描画
  Game/         プレイ状態（CaseSession）、日付、星・連続日数
  Persistence/  SwiftData（CaseResult, DailyResult）
  UI/           画面（Home, Case, Result, Settings）とテーマ
  Resources/Cases/  第1章（chapter1.json と英語の chapter1.en.json）
specs/002-who-is-lying/  仕様・英語対応・リリース計画
app-store/      App Store のメタデータ（ja / en）
tools/store-screenshots/  ストア用スクリーンショット合成
```

## ビルドとテスト
```bash
open ClaudeBestGame.xcodeproj   # iPhone シミュレータで Cmd+R
xcodebuild test -scheme ClaudeBestGame \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:ClaudeBestGameTests
```
iOS 17 以上。

## サポート・プライバシー
[SUPPORT.md](SUPPORT.md)

## ライセンス
© 2026 Chia-Wei Chang. All rights reserved.
