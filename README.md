# ウソつきは誰だ？ / Who's Lying?

> ルールはひとつ。**犯人だけが嘘をつく。**
> 証言と現場の証拠を見比べ、矛盾する2つを線で結べば事件解決。1件およそ60秒。

iPhone 向けの推理パズル。毎日1つ新しい事件が届き、本編「事件簿」では手作りの事件に挑める。
（旧名「白い嘘 — Loops of Truth」を v2.0 で全面リニューアル）

## 特徴
- **矛盾を線で結ぶ**：正しく結ぶと「虚偽」のスタンプが押される
- **今日の事件**：日付から決まる自動生成。全員が同じ事件に挑む。過去の事件も遊べ、結果カードとリンクで共有できる
- **必ず論理で解ける**：Solver が全事件の答えがちょうど1つであることを検証し、聞き込みを最小にしても当てずっぽうが要らないことも確かめる
- **事件簿**：全5章30事件。第1章と各章の1件目は無料、残りは買い切り
- **事件を作って送る**：友達の名前で事件を作り、リンクで送る。Web でも遊べる
- **Web 版**：<https://changch223.github.io/claudebestgame/>
- 事件はオフラインで遊べる（購入・Game Center・共有先の Web 版は通信が必要）。広告なし・開発者によるデータ収集なし。日本語／英語、ダークモード、Dynamic Type、VoiceOver 対応

## 構成
```
ClaudeBestGame/
  App/          エントリポイントと画面遷移
  Domain/       論理モデル（Claim, Solver, Validator, Judge, Deduction）とデイリー生成・描画
  Game/         プレイ状態（CaseSession）、日付、星・連続日数
  Persistence/  SwiftData（CaseResult, DailyResult）
  UI/           画面（Home, Case, Result, Settings）とテーマ
  Services/     購入・通知・Game Center・効果音
  Resources/Cases/  chapter1〜5.json（日本語の正本）と .en.json、custom.json（作る機能の部品）
ClaudeBestGameWidget/  今日の事件のウィジェット
docs/           Web 版とプライバシー（GitHub Pages）
specs/003-next-generation/  v3.0 の仕様と進捗（書いていないことは 002 に従う）
tools/cases/    事件の原稿と検査。`python3 build.py` で JSON を書き出す
tools/case-check/  Swift 側の検査
tools/web-export/, widget-data/, icon/  Web・ウィジェット・アイコンの生成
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
