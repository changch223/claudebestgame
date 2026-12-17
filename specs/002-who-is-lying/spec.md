# 002 — ウソつきは誰だ？（「白い嘘」全面リニューアル）P1 仕様

**Status**: P1 実装対象 / 2026-12-17
**企画書**: https://claude.ai/artifact/A6Pbu86BmXr4ECkJebobWo
**決定事項**: 既存アプリ（同じ Bundle ID `CHIA.ClaudeBestGame`）をメジャーアップデート v2.0 で置き換える。無料 + 本編買い切り ¥480（課金は P2 以降。P1 では実装しない）。

---

## 1. コンセプト

> ルールはひとつ。**犯人だけが嘘をつく。**
> 証言と現場の証拠を見比べ、**矛盾する2つを線で結ぶ**と事件解決。1件 60〜120 秒。

- 登場人物（容疑者）はカードに出ている人だけ。他に人はいない。
- **証拠（clue）は常に真実**。犯人以外の証言もすべて真実。犯人の証言のうち少なくとも1つは嘘。
- プレイヤーの動詞は「2つを結ぶ」「もっと聞く（聞き込み）」「どちらが嘘か選ぶ」の3つだけ。

---

## 2. 論理モデル（Domain・純 Swift・UI 非依存）

### 2.1 世界
- `persons`（2〜4人）、`places`（2〜4か所）、`slots`（1〜2 時間帯）。
- **世界（World）** = 各 slot で各 person がちょうど 1 つの place にいる割り当て。

### 2.2 Claim（原子命題）— すべて 1 つの slot に閉じる
| type | JSON | 真になる条件 |
|---|---|---|
| at | `{"type":"at","person":"A","place":"bar","slot":0}` | A の slot0 の場所 == bar |
| notAt | `{"type":"notAt","person":"A","place":"bar","slot":0}` | A の slot0 の場所 != bar |
| together | `{"type":"together","person":"A","other":"B","slot":0}` | A と B が slot0 で同じ場所 |
| alone | `{"type":"alone","person":"A","slot":0}` | slot0 で A と同じ場所に他の person がいない |
| count | `{"type":"count","place":"bar","slot":0,"n":2}` | slot0 で bar にいる person がちょうど n 人 |

### 2.3 Item（画面上のカード 1 枚 = 結べる単位）
- `kind`: `statement`（speaker あり）/ `clue`（speaker なし、`label` あり）
- `claims`: Claim の配列。**Item の真偽 = 全 claim の AND**。claims が空の Item は常に真（雰囲気用。何と結んでも矛盾しない）。
- `hidden`: true なら最初は伏せられ、「もっと聞く」で開示される（statement のみ）。

### 2.4 Solver（必須 API・テスト必須）
1. `isConsistent(hypothesis h, items)`
   次を満たす World が存在する ⇔ true：
   - clue はすべて真
   - h 以外の人物の statement はすべて真
   - h の statement のうち**少なくとも 1 つが偽**
2. `consistentCulprits(items) -> [PersonID]` — 全 person について 1 を評価。
3. `pairConflicts(a, b) -> Bool` — Item a と b が**両方真になる World が存在しない**なら true（他の Item は無視。World の制約＝各人 1 か所のみ）。
4. `proofPairs(case, revealed)` — 開示済み Item のうち、`pairConflicts` が true かつ少なくとも一方が犯人の statement である組。
5. `minAsks(case)` — 伏せ Item の部分集合を総当たりし（伏せは最大 8 個）、proofPairs が 1 つ以上できる最小の開示数。

**性能**: World 全列挙は最大 4^(4×2)=65,536。slot ごとに「その slot に閉じた制約（単一 slot の Item と clue）」で事前に枝刈りした割り当て集合を作り、slot 間の直積で残りを検査すること。Debug ビルドのテストで 1 事件あたり 50ms 以内を目安。

### 2.5 事件の妥当性（Validator・テスト必須）
`CaseValidator.validate(case)` がすべて満たすこと：
- `consistentCulprits(全 Item 開示) == [case.culprit]`（解がちょうど 1 つ）
- 犯人以外の statement と clue の全体が同時に真になる World が存在する
- 全開示時に proofPairs が 1 つ以上ある
- 参照される person / place / slot ID がすべて定義済み

---

## 3. 判定ルール（プレイヤーが 2 つを結んだとき）

| 結んだ組 | 結果 |
|---|---|
| `pairConflicts == false` | **ミス**（「この2つは矛盾していない」）。信用 −1。両カードが揺れる。 |
| 犯人の statement ↔ clue | **解決**（決め手） |
| 犯人の statement ↔ 犯人の別の statement | **解決**（自己矛盾） |
| 犯人の statement ↔ 犯人以外の statement | **「どちらが嘘？」** 2人の顔から選ぶ。犯人を選べば**解決**、外せば**ミス** |
| その他で conflict | 妥当な事件では起こらない。起きた場合はミス扱い（assert でログ） |

- **信用（ミス許容）は 3**。0 になったら「迷宮入り」で失敗。
- **聞き込みは 1 事件 3 回まで**。伏せ証言のある人物カードに「もっと聞く」ボタン。
- **星**：解決時 `3 − ミス数 − (聞き込み数 > minAsks ? 1 : 0)`、最低 1。ヒントは P1 では実装しない。
- タイマー：最初の操作からではなく**事件画面表示時**から計測（mm:ss）。

---

## 4. コンテンツ

### 4.1 本編 第1章（手作り・同梱 JSON）
`ClaudeBestGame/Resources/Cases/chapter1.json`（作成済み）。6 事件。スキーマは同ファイル参照。
- 各事件に `coach`（赤ペン風の操作ヒント、0〜2 行）がある。最初の事件だけはコーチを目立たせる（チュートリアル画面は作らない）。
- 第 n 事件は第 n−1 事件を解決すると解放。第2〜5章は「近日公開」のロック表示のみ。

### 4.2 デイリー事件（自動生成）
- 日付（端末のローカル日付 `yyyy-MM-dd`）から決定的にシードを作る。**Swift の `hashValue` は使わない**（起動ごとに変わる）。SplitMix64 等を自前実装。
- 事件番号 `#N` = 2026-12-01 を #1 とした通し番号。
- 難度：月〜木 = 3 人・3 か所・1 slot、金 = 4 人・4 か所・1 slot、土日 = 4 人・4 か所・2 slot。
- **生成アルゴリズム**
  1. テーマパックを選ぶ（下記）。人物名は名前プールから重複なしで選ぶ。
  2. 真の World をランダムに作る（少なくとも 1 か所に 2 人以上いる）。犯人を 1 人選び、犯人は crime place（宝石室など）にいる。
  3. 犯人以外の各人：真の World から**真の** statement を 1 つ（at + together/alone のどちらか、または at のみ）。さらに 0〜1 個の伏せ statement（真）。
  4. 犯人：**偽の** statement を 1 つ（自分の場所を偽る at、または誰かとの together を偽る）。0〜1 個の伏せ statement（真でも偽でもよい）。
  5. clue：真の count / at / count=0 を 1〜3 個。
  6. Validator を通るまで「真の clue を 1 つ追加」を最大 4 回試し、だめなら同じシード列の次の値でやり直す（最大 200 回）。失敗しない限り必ず妥当な事件を返す。
  7. 生成は決定的（同じ日付なら全端末で同じ事件）。
- **文章テンプレート**（一人称・です/ます。人物ごとに語尾を少し変えてよい）
  - at(自分): 「{slot}は{place}にいました。」
  - together(自分, Q): 「{Q}さんとずっと一緒でした。」
  - alone(自分): 「誰にも会っていません。」
  - at(他人 Q): 「{slot}、{place}で{Q}さんを見かけました。」※話者自身の at と組で使う
  - notAt(他人 Q): 「{Q}さんは{place}には来ていません。」
  - clue count n≥1: `{place}の{object}：{n}人分` 例「監視室の机：コーヒーカップが1つだけ」
  - clue count 0: 「防犯カメラ：{slot}の{place}には誰も映っていない」
  - clue at(Q): 「入退室ログ：{slot}、{Q}のカードが{place}で使われている」
  - 解説文も自動生成：「{犯人}は『…』と証言したが、{決め手}。嘘をついたのは{犯人}。」
- **テーマパック**（最低 5 つ。各 4 か所以上、それぞれに数える物）
  - 美術館：展示室(足あと)・監視室(コーヒーカップ)・事務室(湯のみ)・収蔵庫(手袋)／盗まれた絵画
  - 洋館：書斎(靴あと)・食堂(皿)・温室(足あと)・玄関ホール(傘)／すり替えられた遺言書
  - 客船：甲板(足あと)・バー(グラス)・機関室(軍手)・宝石室(センサー記録)／消えた真珠
  - オフィス：社長室(入室記録)・会議室(資料)・休憩室(紙コップ)・駐車場(車)／開けられた金庫
  - 学校：図書室(入館記録)・音楽室(譜面台)・体育館(上履き)・屋上(足あと)／破られた画集
  - 時間帯ラベル例：「20時台」「21時台」「放課後」「22時台」

---

## 5. 画面（SwiftUI・iPhone 縦）

### 5.1 アートディレクション「調書と赤ペン」
- 色トークン（ライト／ダーク両対応。`Color` 拡張で一元管理）

  | token | light | dark |
  |---|---|---|
  | paper（背景） | #EEF1F6 | #0E131C |
  | sheet（カード） | #FFFFFF | #171F2D |
  | ink（本文） | #18202F | #E5E9F1 |
  | ink2（補助） | #4B5569 | #9BA6BA |
  | rule（罫線） | #CCD6E6 | #28334A |
  | shu（朱・アクセント） | #CF2A1F | #FF5B4B |
  | warn | #8A6A12 | #E0B84E |
- 事件画面のシートには**薄い横罫線**（32pt 間隔）。
- 見出しは system font の `.black`、本文は system。数字は `.monospacedDigit()`。
- 人物アバター：丸の中に名前の 1 文字目（ink 塗り・sheet 文字）。証拠は点線角丸の枠にアイコン（SF Symbols）。
- 「虚偽」スタンプ：朱の二重丸、−14°回転、1.8 倍から 1.0 倍へ弾むアニメ。決め手の証拠側には「決め手」。

### 5.2 ホーム
- 大見出し「ウソつきは誰だ？」（「？」だけ朱）。
- **今日の事件カード**：`#N`、曜日の難度（★の数）、状態（未挑戦／解決 ⭐⭐⭐・タイム／迷宮入り）、🔥連続日数。タップで開始。解決済みなら結果を表示し共有ボタン。
- **事件簿**：第1章 6 事件のリスト（解決済み＝星とベストタイム、次の事件＝強調、未解放＝鍵）。第2〜5章は章タイトルと「近日公開」。
  章タイトル：第1章 ひとりの嘘／第2章 共犯／第3章 白い嘘／第4章 記憶違い／第5章 黒幕
- 右上に設定（触覚フィードバック ON/OFF、記録のリセット（ページ内確認 UI。`confirm` 系のシステムダイアログでもよい））。

### 5.3 事件画面（中核）
- 上部：事件タイトル、タイマー、信用（●●● → ミスで ○）、聞き込み残り（🔍×3）。
- 冒頭：事件の概要文（intro）と、coach があれば赤ペン風メモ。
- **人物セクション**：人物ごとにカード（アバター・名前・役職）、その下に statement の吹き出し（それぞれが結べる単位）。伏せ statement がある人物には「もっと聞く」ボタン（残り 0 なら無効）。開示時は吹き出しがふわっと出る。
- **現場の証拠セクション**：clue カード（label 太字 + text）。
- **結ぶ操作**（両方実装）
  - タップ→タップ：1 つ目が朱枠で選択状態、2 つ目で判定。同じものを再タップで解除。
  - ドラッグ：Item から指を引くと朱の線が指に追従、別の Item の上で離すと判定。
  - 線は Item の中心同士を結ぶ二次ベジェ（少し弧を描く）。正解時は `trim` で描かれるアニメ。
  - Item の frame は `GeometryReader` + PreferenceKey（または `anchorPreference`）で名前付き座標空間に集めて Overlay の Canvas/Path に描く。スクロールしても線がずれないこと（線は ScrollView の中のコンテンツ座標で描く）。
- **どちらが嘘？**：下からのシートで 2 人の大きなアバターボタン。
- ミス：両カードが揺れる + `.error` 触覚 + 信用 −1。
- 解決：赤線 → スタンプ → `.success` 触覚 → 0.8 秒後に結果画面へ。
- 触覚は `sensoryFeedback`（iOS 17）で。設定で OFF にできる。

### 5.4 結果画面
- 解決：大きく「事件解決」、犯人のアバターと名前、決め手の 2 つ（引用）、explanation、タイム・星・ミス・聞き込み数。
  ボタン：「次の事件へ」（本編）／「ホームへ」／デイリーなら `ShareLink` で共有テキスト：
  ```
  ウソつきは誰だ？ #12
  🕵️ 解決 0:43
  🔍 聞き込み 1/3
  ⭐⭐⭐
  🔥 7日連続
  ```
  失敗時は 2 行目が `❌ 迷宮入り`、星行なし。
- 失敗：「迷宮入り」。本編は「もう一度挑む」（答えは見せない）／「答えを見る」。デイリーは答えを表示（1 日 1 回のみ記録。再挑戦は記録に残らない練習扱い）。

---

## 6. 永続化
- SwiftData。**新しいストアファイル名**（`ModelConfiguration(url:)` で `WhoIsLying.store`）にし、旧スキーマとの衝突を避ける。旧モデルはすべて削除。
- `CaseResult`（caseID unique, solved, bestStars, bestSeconds, attempts）
- `DailyResult`（dateKey unique, number, solved, stars, seconds, asks, mistakes）
- 連続日数：今日（未挑戦なら昨日）から遡って `solved == true` が続く日数。
- 設定は `@AppStorage`（hapticsEnabled）。

---

## 7. 技術・プロジェクト
- 既存 Xcode プロジェクト（`PBXFileSystemSynchronizedRootGroup` なので新ファイルは自動で含まれる）。
- **iOS Deployment Target を全ターゲット 17.0 に下げる**。iOS 18+ 専用 API を使わない。
- `MARKETING_VERSION = 2.0`、`CURRENT_PROJECT_VERSION = 1`。`INFOPLIST_KEY_CFBundleDisplayName = "ウソつきは誰だ？"`。
- 既定アクター隔離は MainActor（既存設定のまま）。Domain の型は `nonisolated` / `Sendable` にしてよい。
- **旧コードは削除**：`Models/ ViewModels/ Services/ Views/ Resources/Personas Resources/FallbackCases` と旧ユニットテスト。Assets（アイコン）は残す。
- 推奨構成：
  ```
  ClaudeBestGame/
    App/WhoIsLyingApp.swift
    Domain/  (Claim, Item, CaseFile, World, Solver, CaseValidator, Judge, SeededRNG, DailyGenerator, ThemePacks, CaseLoader)
    Game/    (CaseSession: @Observable — タイマー・信用・聞き込み・選択状態・判定結果)
    Persistence/ (CaseResult, DailyResult, ProgressStore)
    UI/ Theme/ Home/ Case/ Result/ Settings/
    Resources/Cases/chapter1.json
  ```

## 8. テスト（XCTest または Swift Testing）
- Claim 5 種の真偽。
- `pairConflicts` の代表ケース。
- **chapter1.json の 6 事件すべてが Validator を通る**。期待する `minAsks`：1-1=0, 1-2=0, 1-3=0, 1-4=1, 1-5=0, 1-6=1。
- Judge：1-2 で (b1, k1) → 解決、(b1, c1) → どちらが嘘、(a1, k1) → ミス。
- DailyGenerator：2026-12-01 から 120 日分すべて Validator を通り、同じ日付で 2 回生成すると同一。
- 星計算・連続日数計算。
- `xcodebuild test -scheme ClaudeBestGame -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:ClaudeBestGameTests` が通ること。

## 9. P1 の範囲外（P2 以降）
英語ローカライズ、ウィジェット、Game Center、課金、ヒント、効果音、カスタムフォント、第2〜5章のコンテンツ、ストア素材。
