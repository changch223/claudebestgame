現行の仕様は specs/003-next-generation/spec.md（v3.0）。そこに書いていないことは specs/002-who-is-lying/spec.md に従う。進捗は specs/003-next-generation/progress.md。
技術構成・画面・テスト・範囲はこれらの仕様に従う。specs/001-ios-best-game は旧版の記録で、もう使わない。

- 第1章の事件データ: ClaudeBestGame/Resources/Cases/chapter1.json（解が1つであることをテストで保証する）
- テスト: `xcodebuild test -scheme ClaudeBestGame -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:ClaudeBestGameTests`
