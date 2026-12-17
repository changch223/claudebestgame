現行の仕様は specs/002-who-is-lying/spec.md（「ウソつきは誰だ？」— 「白い嘘」の全面リニューアル）。
技術構成・画面・テスト・範囲はこの仕様に従う。specs/001-ios-best-game は旧版の記録で、もう使わない。

- 第1章の事件データ: ClaudeBestGame/Resources/Cases/chapter1.json（解が1つであることをテストで保証する）
- テスト: `xcodebuild test -scheme ClaudeBestGame -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:ClaudeBestGameTests`
