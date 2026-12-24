import XCTest
import SwiftData
import CryptoKit
@testable import ClaudeBestGame

@MainActor
final class NextGenerationTests: XCTestCase {
    private func chapter(_ n: Int, _ language: CaseLanguage = .ja) throws -> Chapter {
        try XCTUnwrap(CaseLoader.loadChapter(n, language: language), "chapter\(n)")
    }

    private func parts() throws -> CustomParts {
        try XCTUnwrap(CaseLoader.data("custom").flatMap(CustomParts.decode))
    }

    // MARK: 本編

    func testChapterFaces() throws {
        for n in 1...5 {
            let ja = try XCTUnwrap(CaseLoader.loadChapter(n, language: .ja))
            let en = try XCTUnwrap(CaseLoader.loadChapter(n, language: .en))
            XCTAssertEqual(ja.cases.count, 6)
            for (c, e) in zip(ja.cases, en.cases) {
                let faces = c.persons.compactMap(\.face)
                XCTAssertEqual(faces.count, c.persons.count, c.id)
                for f in faces {
                    XCTAssertTrue((0..<FaceSpec.hairCount).contains(f.hair), c.id)
                    XCTAssertTrue((0..<FaceSpec.accessoryCount).contains(f.accessory), c.id)
                    XCTAssertTrue((0..<FaceSpec.skinCount).contains(f.skin), c.id)
                    XCTAssertTrue((0..<FaceSpec.topCount).contains(f.top), c.id)
                }
                XCTAssertEqual(Set(faces.map(\.hair)).count, faces.count, c.id)
                XCTAssertEqual(Set(faces.map(\.top)).count, faces.count, c.id)
                XCTAssertEqual(c.faces, faces, c.id)
                XCTAssertEqual(e.faces, faces, c.id)
            }
        }
    }

    func testDailyAndCustomHaveNoFixedFace() throws {
        for language in [CaseLanguage.ja, .en] {
            let daily = DailyGenerator.generate(dateKey: "2026-12-24", language: language).caseFile
            XCTAssertTrue(daily.persons.allSatisfy { $0.face == nil })
            XCTAssertEqual(daily.faces, FaceSpec.cast(daily.persons.map { ($0.name, $0.role) }))
        }
        let custom = CustomCase(scene: 0, pattern: 0, liar: 0, names: ["あお", "みどり", "ゆき"]).caseFile(parts: try parts(), language: .ja)
        XCTAssertTrue(custom.persons.allSatisfy { $0.face == nil })
    }

    func testMakerRejectsInvisibleAndOversizedNames() {
        for bad in ["\u{3164}", "\u{2800}\u{2800}", "\u{200D}", "\u{200B}\u{FEFF}", "\u{0301}"] {
            XCTAssertNotNil(MakerView.nameProblem([bad, "みどり", "ゆき"]), bad.debugDescription)
        }
        for ok in ["あお", "👨‍👩‍👧", "é", "Ａ"] {
            XCTAssertNil(MakerView.nameProblem([ok, "みどり", "ゆき"]), ok)
        }
        // 8 文字以内でも、結合文字を重ねると受け取り側の上限を超える
        let heavy = ["a", "b", "c"].map { $0 + String(repeating: "\u{0301}", count: 300) }
        XCTAssertNotNil(CustomName.validSet(heavy))
        XCTAssertGreaterThan(CustomCase(scene: 0, pattern: 0, liar: 0, names: heavy).payload.utf8.count, CustomCase.maxPayloadBytes)
        XCTAssertNotNil(MakerView.nameProblem(heavy))
    }

    func testAllChaptersValidAndMinAsks() throws {
        let expected: [Int: [Int]] = [2: [0, 0, 1, 1, 1, 2], 3: [0, 0, 1, 1, 1, 2], 4: [0, 0, 1, 1, 1, 1], 5: [1, 1, 1, 1, 2, 2]]
        for n in 2...5 {
            let ch = try chapter(n)
            XCTAssertEqual(ch.cases.count, 6)
            var asks: [Int] = [], times: [String] = []
            for c in ch.cases {
                XCTAssertEqual(CaseValidator.problems(c), [], c.id)
                let start = Date()
                asks.append(CaseSession.computeMinAsks(c))
                times.append("\(c.id)=\(Int(Date().timeIntervalSince(start) * 1000))ms")
            }
            print("MINASKS-TIME", times.joined(separator: " "))
            XCTAssertEqual(asks, expected[n], "chapter \(n)")
        }
    }

    func testEnglishOverlaysCoverAllIDs() throws {
        for n in 1...5 {
            let data = try XCTUnwrap(CaseLoader.data("chapter\(n).en"))
            let overlay = try JSONDecoder().decode(ChapterEnglish.self, from: data)
            let ja = try chapter(n)
            XCTAssertEqual(Set(overlay.cases.keys), Set(ja.cases.map(\.id)), "chapter \(n)")
            for c in ja.cases {
                let t = try XCTUnwrap(overlay.cases[c.id], c.id)
                XCTAssertEqual(Set(t.places.keys), Set(c.places.map(\.id)), c.id)
                XCTAssertEqual(Set(t.persons.keys), Set(c.persons.map(\.id)), c.id)
                XCTAssertEqual(Set(t.items.keys), Set(c.items.map(\.id)), c.id)
                XCTAssertEqual(t.slots.count, c.slots.count, c.id)
                for i in c.items where i.kind == .clue { XCTAssertNotNil(t.items[i.id]?.label, "\(c.id)/\(i.id)") }
            }
        }
    }

    func testMultiSolverAgreesWithSolverOnSingle() throws {
        var files = try chapter(1).cases
        for d in 0..<30 {
            files.append(DailyGenerator.generate(dateKey: DateKey.key(fromDays: DateKey.days(DateKey.epoch) + d), language: .ja).caseFile)
        }
        for c in files {
            let multi = MultiSolver(c), single = Solver(c)
            XCTAssertEqual(multi.hypotheses(revealed: c.items).map { $0.liars.sorted() }, single.consistentCulprits(items: c.items).map { [$0] }, c.id)
            XCTAssertEqual(multi.minAsks(), single.minAsks(), c.id)
        }
    }

    // MARK: 嘘つきが複数のセッション

    private func firstCase(_ rule: CaseRule) throws -> CaseFile {
        for n in 2...5 {
            if let c = try chapter(n).cases.first(where: { $0.rule == rule }) { return c }
        }
        throw XCTSkip("no case")
    }

    /// その人の決め手を開示して結ぶ
    private func expose(_ liar: String, in session: CaseSession) throws {
        let c = session.caseFile
        let solver = MultiSolver(c)
        let shown = Set(session.visibleItems.map(\.id))
        let proofs = solver.proofs(of: liar, revealed: c.items)
        let pair = try XCTUnwrap(proofs.min { a, b in
            [a.a, a.b].filter { !shown.contains($0) }.count < [b.a, b.b].filter { !shown.contains($0) }.count
        })
        for id in [pair.a, pair.b] {
            let speaker = c.item(id)?.speaker
            while !session.visibleItems.contains(where: { $0.id == id }), session.asksLeft > 0, let speaker {
                session.ask(person: speaker)
            }
        }
        session.connect(pair.a, pair.b)
        if session.pendingChoice != nil { session.choose(person: liar) }
    }

    func testAccomplicesFlow() throws {
        let c = try firstCase(.accomplices)
        let session = CaseSession(caseFile: c)
        try expose(c.liars[0], in: session)
        XCTAssertEqual(session.foundCount, 1)
        XCTAssertEqual(session.phase, .playing)
        XCTAssertEqual(session.stamp(forPerson: c.liars[0]), AppLanguage.tr("虚偽"))
        XCTAssertNil(session.stamp(forPerson: c.liars[1]))
        XCTAssertEqual(session.mood(of: c.liars[0]), .caught)
        XCTAssertEqual(session.mood(of: c.liars[1]), .calm)
        // 同じ組をもう一度結んでも減点しない
        let pair = session.found[0].pair
        session.connect(pair.a, pair.b)
        XCTAssertEqual(session.mistakes, 0)
        XCTAssertEqual(session.foundCount, 1)
        XCTAssertEqual(session.message, AppLanguage.tr("その嘘はもう見抜いた"))
        try expose(c.liars[1], in: session)
        XCTAssertEqual(session.phase, .solved)
        XCTAssertFalse(session.askingCulprit)
        XCTAssertEqual(session.stars, 3)
        XCTAssertEqual(Set(session.liarProofs.keys), Set(c.liars))
    }

    func testCulpritQuestionFlow() async throws {
        for rule in [CaseRule.whiteLie, .mistake] {
            let c = try firstCase(rule)
            let session = CaseSession(caseFile: c)
            try expose(c.liars[0], in: session)
            try expose(c.liars[1], in: session)
            XCTAssertEqual(session.phase, .playing)
            XCTAssertFalse(session.canAct)
            // 端末の負荷で遅れることがあるので、条件を待つ
            for _ in 0..<300 where !session.askingCulprit { try await Task.sleep(for: .milliseconds(100)) }
            XCTAssertTrue(session.askingCulprit)
            for l in c.liars { XCTAssertEqual(session.stamp(forPerson: l), AppLanguage.tr("事実と違う")) }
            let wrong = try XCTUnwrap(c.liars.first { $0 != c.culprit })
            session.chooseCulprit(wrong)
            XCTAssertEqual(session.trust, CaseSession.maxTrust - 1)
            XCTAssertEqual(session.phase, .playing)
            XCTAssertEqual(session.message, AppLanguage.tr("犯人はその人ではない"))
            session.chooseCulprit(c.culprit)
            XCTAssertEqual(session.phase, .solved)
            XCTAssertLessThanOrEqual(session.stars, 2)
        }
    }

    func testMultiMisses() throws {
        let c = try firstCase(.accomplices)
        let session = CaseSession(caseFile: c)
        let solver = Solver(c)
        let visible = session.visibleItems
        var pair: (Item, Item)?
        for a in visible {
            for b in visible where a.id < b.id && !solver.pairConflicts(a, b) { pair = (a, b) }
        }
        let (a, b) = try XCTUnwrap(pair)
        session.connect(a.id, b.id)
        XCTAssertEqual(session.mistakes, 1)
        session.connect(a.id, b.id)
        session.connect(a.id, b.id)
        XCTAssertEqual(session.phase, .failed)
    }

    // MARK: デイリーの凍結

    private static let hashes = [
        "2161eb03cab6d433", "5a7db04232823d0a", "f8332611e36c0ff5", "cbca0dec8c7c77d4", "2a2d13fc6d69c2f1",
        "ef087fdc368b743e", "e9353b68888e82fd", "c1997a31a90b47b1", "23820b4b47628dd6", "c4379ae245824184",
        "a63d9bd103fce26b", "175557d336866090", "4d0fc7bb29c70813", "5a35db84b27cfcc2", "09cb640e63537477",
        "b3993c63ae05b941", "4d54b31f6d741dcf", "165e3934cdf2cced", "d14f59821decd323", "d38cf086dc18dc80",
        "3e2937285b8abe98", "bb6874bd5813f544", "5e568d601e5b403c", "c8084ad78ef8f2ae", "ac0c599efb5dc057",
        "15b6c1a1148d86b8", "391efae4d6a1f080", "21e872758cea79e8", "60feb70ac1bb400b", "23977a80ef49da7c",
        "b1fff9870452e8cc", "ab0128bd7dff24b3", "83ff64a74058770e", "db90cb087850322a", "9afe9f3a5dc6e059",
        "4cde78609c82e863", "61432c3c5d806304", "7e0ca7ebcc3133b2", "974f46f11354eb10", "c8d74d2334babebf",
        "6a56000b634606c3", "5ccc04db99d1b56f", "d824dcba0a530653", "c2f908fcb3e87a26", "3b2926ff640e36dd",
        "726a876ebcb1e4dd", "da4ab33c35cbcd52", "b5c4cd2c26e7ce5a", "f3bbccf1596d53f5", "a6a0de26c1fed6d2",
        "771f3217fde89438", "83399d5104e0c7d6", "e306467f51be1a6b", "0c89666f0d1a8798", "3b2be624b1a0945a",
        "f4ceeba8c1ade943", "df4db0fa41cd10fb", "c7bef7a762d536f6", "81ddedd07e1afaa7", "569eac60ad276752"
    ]

    private func canonical(_ l: DailyLogic) -> String {
        let e = JSONEncoder(); e.outputFormatting = [.sortedKeys]
        let items = l.specs.map { s in
            "\(s.id)|\(s.speaker ?? -1)|\(s.hidden)|" + String(data: try! e.encode(s.claims), encoding: .utf8)!
                + "|" + s.phrases.map { "\($0.kind.rawValue),\($0.slot),\($0.place ?? -1),\($0.other ?? -1)" }.joined(separator: ";")
        }
        return (["\(l.dateKey)|\(l.themeIndex)|\(l.nameIdx)|\(l.roleIdx)|\(l.placeIdx)|\(l.slotCount)|\(l.tones.map(\.rawValue))|\(l.culprit)|\(l.crimeSlot)|\(l.crimePlace)|\(l.truth)"] + items)
            .joined(separator: "\n")
    }

    func testDailyLogicIsFrozen() {
        for (i, expected) in Self.hashes.enumerated() {
            let key = DateKey.key(fromDays: DateKey.days(DateKey.epoch) + i)
            let text = canonical(DailyGenerator.generateLogic(dateKey: key).logic)
                // テストターゲットでは型名にモジュール名が付くことがあるので取り除く
                .replacingOccurrences(of: "ClaudeBestGame.", with: "")
            let hash = SHA256.hash(data: Data(text.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
            XCTAssertEqual(hash, expected, key)
        }
    }

    // MARK: 作った事件

    func testEveryCustomCaseIsValid() throws {
        let p = try parts()
        for s in p.scenes.indices {
            for (n, pattern) in p.patterns.enumerated() {
                for l in 0..<3 {
                    for language in [CaseLanguage.ja, .en] {
                        let c = CustomCase(scene: s, pattern: n, liar: l, names: ["あお", "みどり", "{X}"])
                            .caseFile(parts: p, language: language)
                        let tag = "s\(s) p\(n) l\(l) \(language)"
                        XCTAssertEqual(CaseValidator.problems(c), [], tag)
                        XCTAssertEqual(c.culprit, CustomCase.personIDs[l], tag)
                        XCTAssertEqual(c.persons.map(\.name), ["あお", "みどり", "{X}"], tag)
                        XCTAssertEqual(Solver(c).minAsks(), pattern.minAsks, tag)
                        let solver = Solver(c)
                        var conflicts: Set<Set<String>> = []
                        for a in c.items {
                            for b in c.items where a.id < b.id && solver.pairConflicts(a, b) { conflicts.insert([a.id, b.id]) }
                        }
                        XCTAssertEqual(conflicts, Set(pattern.conflicts.map(Set.init)), tag)
                    }
                }
            }
        }
    }

    func testCustomLinkRoundTripAndBrokenInput() throws {
        let p = try parts()
        let c = CustomCase(scene: 2, pattern: 3, liar: 1, names: ["たろう", "Bob", "はなこ"])
        XCTAssertTrue(c.link.hasPrefix("https://changch223.github.io/claudebestgame/#c="))
        XCTAssertFalse(c.payload.contains("="))
        XCTAssertEqual(CustomCase(payload: c.payload, parts: p), c)

        func encode(_ json: String) -> String {
            Data(json.utf8).base64EncodedString().replacingOccurrences(of: "+", with: "-")
                .replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
        }
        XCTAssertNotNil(CustomCase(payload: encode(#"{"v":1,"s":0,"p":0,"l":0,"n":["a","b","c"]}"#), parts: p))
        let broken = [
            "", "!!!", "abc", c.payload + "=", String(c.payload.dropLast(6)), String(repeating: "A", count: 3000),
            encode("[]"),
            encode(#"{"v":2,"s":0,"p":0,"l":0,"n":["a","b","c"]}"#),
            encode(#"{"v":1,"s":6,"p":0,"l":0,"n":["a","b","c"]}"#),
            encode(#"{"v":1,"s":0,"p":-1,"l":0,"n":["a","b","c"]}"#),
            encode(#"{"v":1,"s":0,"p":0,"l":3,"n":["a","b","c"]}"#),
            encode(#"{"v":1,"s":0,"p":0,"l":0,"n":["a","b"]}"#),
            encode(#"{"v":1,"s":0,"p":0,"l":0,"n":["a","a","c"]}"#),
            encode(#"{"v":1,"s":0,"p":0,"l":0,"n":["a"," ","c"]}"#),
            encode(#"{"v":1,"s":0,"p":0,"l":0,"n":["a","x.com","c"]}"#),
            encode(#"{"v":1,"s":0,"p":0,"l":0,"n":["a","123456789","c"]}"#),
        ]
        for b in broken { XCTAssertNil(CustomCase(payload: b, parts: p), b) }
        XCTAssertEqual(CustomName.valid("  あ\nい\u{7} "), "あい")
        XCTAssertEqual(CustomName.valid("か\u{3099}"), "が")
    }

    func testDeepLink() {
        func link(_ s: String) -> DeepLink? { DeepLink(url: URL(string: s)!) }
        XCTAssertEqual(link("wholies://today"), .today)
        XCTAssertEqual(link("wholies://d/12"), .number(12))
        XCTAssertEqual(link("wholies://c/abc-_1"), .custom("abc-_1"))
        XCTAssertNil(link("wholies://d/0"))
        XCTAssertNil(link("wholies://d/x"))
        XCTAssertNil(link("wholies://c"))
        XCTAssertNil(link("https://today"))
    }

    func testCustomStore() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "custom-test"))
        defaults.removePersistentDomain(forName: "custom-test")
        CustomStore.add("a", to: defaults)
        CustomStore.add("b", to: defaults)
        CustomStore.add("a", to: defaults)
        XCTAssertEqual(CustomStore.all(defaults), ["a", "b"])
        CustomStore.remove("a", from: defaults)
        XCTAssertEqual(CustomStore.all(defaults), ["b"])
        defaults.removePersistentDomain(forName: "custom-test")
    }

    // MARK: 過去の事件・連続日数・共有

    func testPastPlaysDoNotCountForStreak() throws {
        let ctx = ModelContext(ProgressStore.makeInMemoryContainer())
        func record(_ key: String, solved: Bool = true, playedOn: String) {
            ProgressStore.recordDaily(ctx, dateKey: key, solved: solved, stars: 3, seconds: 10, asks: 0, mistakes: 0, playedOn: playedOn)
        }
        record("2026-12-20", playedOn: "2026-12-20")
        record("2026-12-21", playedOn: "2026-12-23")   // 後から解いた
        record("2026-12-22", playedOn: "2026-12-22")
        func streak() -> Int { Streak.current(results: ProgressStore.dailyResults(ctx), today: "2026-12-23") }
        XCTAssertEqual(streak(), 1)
        // 過去日の失敗は、連続を切る判定にも使わない
        record("2026-12-23", solved: false, playedOn: "2026-12-24")
        XCTAssertEqual(streak(), 1)
        // 旧データ（playedOn なし）は当日扱い
        XCTAssertNil(DailyResult(dateKey: "k", number: 1, solved: true, stars: 1, seconds: 1, asks: 0, mistakes: 0).playedOn)
        XCTAssertTrue(DailyResult(dateKey: "k", number: 1, solved: true, stars: 1, seconds: 1, asks: 0, mistakes: 0).playedOnTime)
    }

    /// 共有カードの人数が、実際の嘘つきの人数と合う
    @MainActor
    func testShareTaglineMatchesLiars() {
        for c in Library.shared.allCases {
            let line = ShareCardView.tagline(for: c)
            let three = line == AppLanguage.tr("この中に、事実と違う話が3人分。")
            XCTAssertEqual(three, c.liars.count == 3, c.id)
        }
    }

    func testShareLinks() {
        let chapter = ShareText.chapter(2, index: 3, solved: true, seconds: 65, asks: 1, stars: 2, language: .ja)
        XCTAssertEqual(chapter, "ウソつきは誰だ？ 第2章 第3事件\n🕵️ 解決 1:05\n🔍 聞き込み 1/3\n⭐⭐\nhttps://changch223.github.io/claudebestgame/")
        let c = CustomCase(scene: 0, pattern: 0, liar: 0, names: ["a", "b", "c"])
        XCTAssertTrue(ShareText.custom(c, title: "T", language: .en).hasSuffix(c.link))
    }

    func testArchiveMonths() {
        XCTAssertTrue(ArchiveView.months(today: "2026-12-01").isEmpty)
        let months = ArchiveView.months(today: "2027-01-03")
        XCTAssertEqual(months.map(\.month), [1, 12])
        XCTAssertEqual(months[1].days.compactMap { $0 }.count, 31)
        XCTAssertEqual(months[0].days.compactMap { $0 }, ["2027-01-01", "2027-01-02"])
        XCTAssertEqual(months[1].lead, 2) // 2026-12-01 は火曜（日曜始まり）
    }

    // MARK: 解放・レビュー・実績

    func testUnlockRule() {
        XCTAssertEqual(Unlock.state(chapter: 3, position: 0, previousSolved: false, purchased: false), .open)
        XCTAssertEqual(Unlock.state(chapter: 1, position: 1, previousSolved: true, purchased: false), .open)
        XCTAssertEqual(Unlock.state(chapter: 1, position: 1, previousSolved: false, purchased: true), .needsPrevious)
        XCTAssertEqual(Unlock.state(chapter: 2, position: 1, previousSolved: true, purchased: false), .needsPurchase)
        XCTAssertEqual(Unlock.state(chapter: 2, position: 1, previousSolved: false, purchased: true), .needsPrevious)
        XCTAssertEqual(Unlock.state(chapter: 5, position: 5, previousSolved: true, purchased: true), .open)
        XCTAssertEqual(Library.shared.allCases.count, 30)
        XCTAssertEqual(Library.shared.next(after: "1-6")?.id, "2-1")
    }

    func testReviewAndAchievements() {
        XCTAssertTrue(ReviewPrompt.shouldAsk(solved: true, mistakes: 0, totalSolved: 3, version: "3.0", askedVersion: "2.0"))
        XCTAssertFalse(ReviewPrompt.shouldAsk(solved: true, mistakes: 0, totalSolved: 3, version: "3.0", askedVersion: "3.0"))
        XCTAssertFalse(ReviewPrompt.shouldAsk(solved: true, mistakes: 1, totalSolved: 9, version: "3.0", askedVersion: nil))
        XCTAssertFalse(ReviewPrompt.shouldAsk(solved: true, mistakes: 0, totalSolved: 2, version: "3.0", askedVersion: nil))
        XCTAssertEqual(GameCenterService.earned(totalSolved: 1, streak: 7, solvedCases: ["1-1"], allCases: ["1-1", "1-2"]), [.firstSolve, .streak7])
        XCTAssertEqual(GameCenterService.earned(totalSolved: 40, streak: 30, solvedCases: ["1-1"], allCases: ["1-1"]),
                       [.firstSolve, .streak7, .streak30, .casebookComplete])
    }

    func testEveryFaceRenders() {
        for hair in 0..<FaceSpec.hairCount {
            for accessory in 0..<FaceSpec.accessoryCount {
                let spec = FaceSpec(hair: hair, accessory: accessory, skin: hair % 4, top: (hair + accessory) % 6)
                XCTAssertNotNil(ShareCardView(heading: "h", tagline: "t", result: "r", faces: [spec, spec, spec]).image())
            }
        }
    }
}
