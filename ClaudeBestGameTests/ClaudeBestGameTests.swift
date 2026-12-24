import XCTest
import SwiftData
@testable import ClaudeBestGame

@MainActor
final class DomainTests: XCTestCase {
    // MARK: ヘルパ

    private func chapter() throws -> Chapter {
        let url = try XCTUnwrap(Bundle(for: CaseLoaderToken.self).url(forResource: "chapter1", withExtension: "json")
                                ?? Bundle.main.url(forResource: "chapter1", withExtension: "json"))
        return try XCTUnwrap(CaseLoader.decode(Data(contentsOf: url)))
    }

    private func assign(_ pairs: [String: String]) -> [String: String] { pairs }

    // MARK: Claim 5 種

    func testClaimTruth() {
        let w = ["A": "bar", "B": "bar", "C": "deck"]
        XCTAssertTrue(Claim(type: .at, person: "A", place: "bar").holds(in: w))
        XCTAssertFalse(Claim(type: .at, person: "C", place: "bar").holds(in: w))
        XCTAssertTrue(Claim(type: .notAt, person: "C", place: "bar").holds(in: w))
        XCTAssertFalse(Claim(type: .notAt, person: "A", place: "bar").holds(in: w))
        XCTAssertTrue(Claim(type: .together, person: "A", other: "B").holds(in: w))
        XCTAssertFalse(Claim(type: .together, person: "A", other: "C").holds(in: w))
        XCTAssertTrue(Claim(type: .alone, person: "C").holds(in: w))
        XCTAssertFalse(Claim(type: .alone, person: "A").holds(in: w))
        XCTAssertTrue(Claim(type: .count, place: "bar", n: 2).holds(in: w))
        XCTAssertTrue(Claim(type: .count, place: "deck", n: 1).holds(in: w))
        XCTAssertTrue(Claim(type: .count, place: "hold", n: 0).holds(in: w))
        XCTAssertFalse(Claim(type: .count, place: "bar", n: 1).holds(in: w))
    }

    // MARK: pairConflicts

    func testPairConflictsRepresentative() throws {
        let c = try XCTUnwrap(chapter().cases.first { $0.id == "1-2" })
        let s = Solver(c)
        func item(_ id: String) -> Item { c.item(id)! }
        XCTAssertTrue(s.pairConflicts(item("b1"), item("k1")))
        XCTAssertFalse(s.pairConflicts(item("a1"), item("k1")))
        // 同じ人の at が別の場所なら conflict
        let x = Item(id: "x", kind: .statement, speaker: "A", text: "", claims: [Claim(type: .at, person: "A", place: "office", slot: 0)])
        let y = Item(id: "y", kind: .statement, speaker: "A", text: "", claims: [Claim(type: .at, person: "A", place: "gallery", slot: 0)])
        XCTAssertTrue(s.pairConflicts(x, y))
        // 空 claims は何とも矛盾しない
        let z = Item(id: "z", kind: .statement, speaker: "A", text: "雰囲気")
        XCTAssertFalse(s.pairConflicts(z, x))
    }

    // MARK: 第1章

    func testChapter1ValidAndMinAsks() throws {
        let ch = try chapter()
        XCTAssertEqual(ch.cases.count, 6)
        let expected = ["1-1": 0, "1-2": 0, "1-3": 0, "1-4": 1, "1-5": 0, "1-6": 1]
        for c in ch.cases {
            XCTAssertEqual(CaseValidator.problems(c), [], c.id)
            XCTAssertEqual(Solver(c).minAsks(), expected[c.id], c.id)
        }
    }

    func testChapter1ProofPairsMatchReference() throws {
        let ch = try chapter()
        let expected: [String: [ProofPair]] = [
            "1-1": [.init(a: "a1", b: "k1")],
            "1-2": [.init(a: "b1", b: "c1"), .init(a: "b1", b: "k1")],
            "1-3": [.init(a: "a1", b: "b1"), .init(a: "b1", b: "c1")],
            "1-4": [.init(a: "a2", b: "c1")],
            "1-5": [.init(a: "b1", b: "d1")],
            "1-6": [.init(a: "a2", b: "c1"), .init(a: "c2", b: "k1")],
        ]
        for c in ch.cases {
            XCTAssertEqual(Solver(c).proofPairs(), expected[c.id], c.id)
        }
    }

    func testSolverSpeed() throws {
        let c = try XCTUnwrap(chapter().cases.last)
        let t = Date()
        _ = CaseValidator.problems(c)
        _ = Solver(c).minAsks()
        XCTAssertLessThan(Date().timeIntervalSince(t), 0.05)
    }

    // MARK: Judge

    func testJudge() throws {
        let c = try XCTUnwrap(chapter().cases.first { $0.id == "1-2" })
        let s = Solver(c)
        func j(_ a: String, _ b: String) -> Verdict { Judge.judge(c.item(a)!, c.item(b)!, solver: s) }
        XCTAssertEqual(j("b1", "k1"), .solved(.clue))
        XCTAssertEqual(j("b1", "c1"), .askWhoLies(personA: "B", personB: "C"))
        XCTAssertEqual(j("a1", "k1"), .miss(.noConflict))
        XCTAssertEqual(Judge.resolveChoice("B", in: c), .solved(.pickedLiar))
        XCTAssertEqual(Judge.resolveChoice("C", in: c), .miss(.wrongLiar))
    }

    func testSessionFlow() throws {
        let c = try XCTUnwrap(chapter().cases.first { $0.id == "1-2" })
        let session = CaseSession(caseFile: c)
        session.tap("a1"); session.tap("k1")
        XCTAssertEqual(session.trust, 2)
        XCTAssertEqual(session.mistakes, 1)
        session.tap("b1"); session.tap("c1")
        XCTAssertNotNil(session.pendingChoice)
        session.choose(person: "B")
        XCTAssertEqual(session.phase, .solved)
        XCTAssertEqual(session.stars, 2)
    }

    // MARK: デイリー

    func testDailyGeneratorValidAndDeterministic() {
        var total = 0, maxRestarts = 0
        for d in 0..<120 {
            let key = DateKey.key(fromDays: DateKey.days(DateKey.epoch) + d)
            let g = DailyGenerator.generate(dateKey: key, language: .ja)
            XCTAssertEqual(CaseValidator.problems(g.caseFile), [], key)
            XCTAssertLessThanOrEqual(Solver(g.caseFile).minAsks() ?? 99, 3, key)
            XCTAssertLessThan(g.restarts, DailyGenerator.maxRestarts, key)
            XCTAssertEqual(DailyGenerator.generate(dateKey: key, language: .ja).caseFile, g.caseFile, key)
            let diff = DailyDifficulty.forDate(key)
            XCTAssertEqual(g.caseFile.persons.count, diff.persons)
            XCTAssertEqual(g.caseFile.places.count, diff.places)
            XCTAssertEqual(g.caseFile.slots.count, diff.slots)
            total += g.restarts
            maxRestarts = max(maxRestarts, g.restarts)
        }
        print("DAILY-STATS restarts avg=\(Double(total) / 120) max=\(maxRestarts)")
    }

    func testDailyDifferentDaysDiffer() {
        XCTAssertNotEqual(DailyGenerator.generate(dateKey: "2026-12-01", language: .ja).caseFile,
                          DailyGenerator.generate(dateKey: "2026-12-02", language: .ja).caseFile)
    }

    func testDailySample() {
        for key in ["2026-12-17", "2026-12-20"] {
            let c = DailyGenerator.generate(dateKey: key, language: .ja).caseFile
            var out = "DAILY-SAMPLE \(c.id) 「\(c.title)」\n\(c.intro)\n"
            out += "時間帯: \(c.slots.joined(separator: " / "))\n"
            out += "場所: \(c.places.map(\.name).joined(separator: " / "))\n"
            for p in c.persons { out += "人物 \(p.id) \(p.name)（\(p.role)）\n" }
            for i in c.items {
                let who = i.kind == .statement ? "\(c.person(i.speaker)?.name ?? "")" : "証拠[\(i.label ?? "")]"
                out += "- \(i.id) \(who)\(i.hidden ? "(伏せ)" : ""): \(i.text)\n"
            }
            out += "犯人: \(c.culprit) \(c.person(c.culprit)?.name ?? "")\n解説: \(c.explanation)\nminAsks: \(Solver(c).minAsks() ?? -1)\n"
            print(out)
        }
    }

    // MARK: 日付・星・連続

    func testDateKeys() {
        XCTAssertEqual(DateKey.number("2026-12-01"), 1)
        XCTAssertEqual(DateKey.number("2026-12-17"), 17)
        XCTAssertEqual(DateKey.weekday("2026-12-17"), 3) // 木曜
        XCTAssertEqual(DateKey.weekday("2026-12-19"), 5) // 土曜
        XCTAssertEqual(DateKey.previous("2027-01-01"), "2026-12-31")
        XCTAssertEqual(DateKey.previous("2028-03-01"), "2028-02-29")
        XCTAssertEqual(DailyDifficulty.forDate("2026-12-04").persons, 4) // 金
        XCTAssertEqual(DailyDifficulty.forDate("2026-12-05").slots, 2)    // 土
    }

    func testDateKeyIgnoresDeviceCalendar() {
        let date = Date(timeIntervalSince1970: 1_797_508_800) // 2026-12-17 12:00 UTC
        for id in [Calendar.Identifier.gregorian, .japanese, .buddhist, .republicOfChina, .islamicCivil] {
            var cal = Calendar(identifier: id)
            cal.timeZone = TimeZone(identifier: "UTC")!
            XCTAssertEqual(DateKey.key(for: date, calendar: cal), "2026-12-17", "\(id)")
        }
    }

    func testValidatorRequiredFields() throws {
        var c = try XCTUnwrap(chapter().cases.first)
        c.items[0].claims = [Claim(type: .at, person: "A", place: nil, slot: 0)]
        XCTAssertFalse(CaseValidator.problems(c).isEmpty)
        XCTAssertEqual(CaseValidator.missingField(Claim(type: .count, place: "x")), "n")
        XCTAssertEqual(CaseValidator.missingField(Claim(type: .together, person: "A")), "other")
        XCTAssertNil(CaseValidator.missingField(Claim(type: .alone, person: "A")))
    }

    /// 365 日分の走査
    func testDailyScan365() {
        var m = [String: Int]()
        func bump(_ k: String, _ n: Int = 1) { m[k, default: 0] += n }
        var toneCulprit = [Tone: Int](), toneTotal = [Tone: Int]()
        var kindCulprit = [PhraseKind: Int](), kindOther = [PhraseKind: Int]()
        var needAsksDays = 0, culpritOnlyDays = 0, restartsTotal = 0, restartsMax = 0
        // 伏せ／表を分けた型ごとの (犯人, 全体)
        var hiddenKind = [PhraseKind: (c: Int, t: Int)](), visibleKind = [PhraseKind: (c: Int, t: Int)]()
        var hiddenAll = (c: 0, t: 0), visibleAll = (c: 0, t: 0)
        var touchCulprit = (hit: 0, t: 0), touchOther = (hit: 0, t: 0)
        var noHidden = (culprit: 0, t: 0), allPersons = (culprit: 0, t: 0)
        let ids = DailyLogic.personIDs
        let start = DateKey.days(DateKey.epoch)
        for d in 0..<365 {
            let key = DateKey.key(fromDays: start + d)
            let g = DailyGenerator.generate(dateKey: key, language: .ja)
            let c = g.caseFile, logic = g.logic
            restartsTotal += g.restarts
            restartsMax = max(restartsMax, g.restarts)
            if !CaseValidator.validate(c) { bump("invalid") }
            let solver = Solver(c)
            let culpritID = c.culprit
            let crimeID = logic.placeID(logic.crimePlace)
            if [1, 3, 5, 6].contains(DateKey.weekday(key)) {
                needAsksDays += 1
                if (solver.minAsks() ?? 0) < 1 { bump("needAsksViolation") }
                if DailyGenerator.culpritHiddenAloneSolves(logic) { culpritOnlyDays += 1 }
            }
            // 1 事件の中で同じ口調が 3 人以上にならない
            let toneCounts = Dictionary(grouping: logic.tones, by: { $0 }).values.map(\.count)
            if (toneCounts.max() ?? 0) >= 3 { bump("toneThreeOrMore") }
            if toneCounts.filter({ $0 >= 2 }).count > 1 { bump("toneTwoPairs") }
            if !Deduction.isFairlySolvable(c, solver: solver) { bump("guessOnlyDay") }
            for p in 0..<logic.personCount {
                let mine = logic.specs.filter { $0.speaker == p }
                let isCul = ids[p] == culpritID
                let touches = mine.contains { $0.claims.contains { $0.place == crimeID } }
                if isCul { touchCulprit.t += 1; if touches { touchCulprit.hit += 1 } } else { touchOther.t += 1; if touches { touchOther.hit += 1 } }
                allPersons.t += 1; if isCul { allPersons.culprit += 1 }
                if !mine.contains(where: { $0.hidden }) { noHidden.t += 1; if isCul { noHidden.culprit += 1 } }
            }
            var hiddenPhrases: [[Phrase]] = []
            for (i, spec) in logic.specs.enumerated() where spec.clue == nil {
                let item = c.items[i]
                let speaker = spec.speaker!
                let isCulprit = ids[speaker] == culpritID
                if spec.hidden { hiddenAll.t += 1; if isCulprit { hiddenAll.c += 1 } } else { visibleAll.t += 1; if isCulprit { visibleAll.c += 1 } }
                toneTotal[logic.tones[speaker], default: 0] += 1
                if isCulprit { toneCulprit[logic.tones[speaker], default: 0] += 1 }
                // 1 つの証言の中で同じ時間帯ラベルを 2 回以上出さない
                if c.slots.count > 1 || spec.phrases.count > 1 {
                    for label in c.slots where item.text.components(separatedBy: label).count > 2 { bump("repeatedSlotLabel") }
                }
                for ph in spec.phrases {
                    if spec.hidden {
                        hiddenKind[ph.kind, default: (0, 0)].t += 1; if isCulprit { hiddenKind[ph.kind, default: (0, 0)].c += 1 }
                    } else {
                        visibleKind[ph.kind, default: (0, 0)].t += 1; if isCulprit { visibleKind[ph.kind, default: (0, 0)].c += 1 }
                    }
                    if isCulprit { kindCulprit[ph.kind, default: 0] += 1 } else { kindOther[ph.kind, default: 0] += 1 }
                    // notAt: 非犯人の話者は、その時間帯にその場所にいる
                    if ph.kind == .notAt, !isCulprit, logic.truth[ph.slot][speaker] != ph.place { bump("notAtSpeakerAbsent") }
                    // 見かけた: 話者自身も同じ場所・同じ時間帯にいる
                    if ph.kind == .saw {
                        let own = spec.claims.contains { $0.type == .at && $0.person == ids[speaker] && $0.place == logic.placeID(ph.place!) && $0.slot == ph.slot }
                        let other = spec.claims.contains { $0.type == .at && $0.person == ids[ph.other!] && $0.place == logic.placeID(ph.place!) && $0.slot == ph.slot }
                        if !own || !other { bump("sawMismatch") }
                    }
                    // 2 slot の日は together / alone / notAt の文に時間帯ラベルが入る
                    if c.slots.count > 1, [.together, .alone, .notAt].contains(ph.kind), !item.text.contains(c.slots[ph.slot]) {
                        bump("ambiguousSlot")
                    }
                }
                guard item.hidden else { continue }
                if hiddenPhrases.contains(where: { $0 == spec.phrases }) { bump("duplicateHidden") }
                hiddenPhrases.append(spec.phrases)
                // 表の証言から導けない
                let visible = c.items.filter { $0.speaker == item.speaker && !$0.hidden }
                var probe = visible.enumerated().map { Item(id: "v\($0.offset)", kind: .clue, text: "", claims: $0.element.claims) }
                var cand = item; cand.id = "probe"
                probe.append(cand)
                if !solver.isConsistent(item.speaker!, items: probe) { bump("redundantHidden") }
                if isCulprit {
                    if item.claims.count == 1, item.claims[0].type == .at, item.claims[0].person == culpritID { bump("culpritAtOnly") }
                    if visible.contains(where: { solver.pairConflicts($0, item) }) { bump("culpritSelfContradiction") }
                    if item.claims.contains(where: { $0.type == .at && $0.person == culpritID && $0.place == crimeID && $0.slot == logic.crimeSlot }) {
                        bump("culpritHiddenRevealsCrime")
                    }
                }
            }
        }
        var report = "SCAN365 \(m.sorted { $0.key < $1.key }) culpritOnlySolves=\(culpritOnlyDays)/\(needAsksDays)"
        report += " restartsAvg=\(Double(restartsTotal) / 365) max=\(restartsMax)\n"
        for t in Tone.allCases {
            report += "tone \(t): culprit \(toneCulprit[t] ?? 0) / total \(toneTotal[t] ?? 0)\n"
        }
        for k in PhraseKind.allCases { report += "kind \(k): culprit \(kindCulprit[k] ?? 0) / other \(kindOther[k] ?? 0)\n" }
        func share(_ x: (c: Int, t: Int)) -> Double { x.t == 0 ? 0 : Double(x.c) / Double(x.t) }
        let hiddenBase = share(hiddenAll), visibleBase = share(visibleAll)
        report += "hidden culprit share overall \(hiddenBase)\n"
        for k in PhraseKind.allCases {
            let h = hiddenKind[k] ?? (0, 0), v = visibleKind[k] ?? (0, 0)
            report += "hidden \(k): \(h.c)/\(h.t) = \(share(h))   visible \(k): \(v.c)/\(v.t) = \(share(v))\n"
            if h.t > 0 { XCTAssertEqual(share(h), hiddenBase, accuracy: 0.10, "hidden \(k)") }
            if v.t > 0 { XCTAssertEqual(share(v), visibleBase, accuracy: 0.10, "visible \(k)") }
        }
        let tc = Double(touchCulprit.hit) / Double(touchCulprit.t), to = Double(touchOther.hit) / Double(touchOther.t)
        report += "crime touch culprit \(tc) others \(to)\n"
        XCTAssertEqual(tc, to, accuracy: 0.10, "crime place touch")
        let noHiddenShare = Double(noHidden.culprit) / Double(noHidden.t), base = Double(allPersons.culprit) / Double(allPersons.t)
        report += "no-hidden persons that are culprit \(noHiddenShare) base \(base)\n"
        XCTAssertEqual(noHiddenShare, base, accuracy: 0.07, "no hidden")
        print(report)
        for key in ["invalid", "needAsksViolation", "notAtSpeakerAbsent", "sawMismatch", "ambiguousSlot", "duplicateHidden",
                    "redundantHidden", "culpritAtOnly", "culpritSelfContradiction", "toneThreeOrMore", "toneTwoPairs", "repeatedSlotLabel", "guessOnlyDay"] {
            XCTAssertEqual(m[key] ?? 0, 0, key)
        }
        for t in Tone.allCases {
            let cul = Double(toneCulprit[t] ?? 0), tot = Double(toneTotal[t] ?? 0)
            XCTAssertGreaterThan(tot, 0, "\(t)")
            XCTAssertGreaterThan(cul, 0, "\(t)")
            XCTAssertTrue(cul / tot >= 0.15 && cul / tot <= 0.50, "tone \(t) culprit rate \(cul / tot)")
        }
        for k in PhraseKind.allCases {
            XCTAssertGreaterThan(kindCulprit[k] ?? 0, 0, "culprit never uses \(k)")
            XCTAssertGreaterThan(kindOther[k] ?? 0, 0, "non-culprit never uses \(k)")
        }
        XCTAssertLessThanOrEqual(Double(culpritOnlyDays) / Double(needAsksDays), 0.40)
        XCTAssertLessThan(restartsMax, DailyGenerator.maxRestarts)
    }

    /// 論理は日付だけで決まり、描画は乱数を使わない
    func testRenderingIsPureFunctionOfLogic() {
        let g = DailyGenerator.generateLogic(dateKey: "2026-12-22")
        XCTAssertEqual(CaseRenderer().render(g.logic), CaseRenderer().render(g.logic))
    }

    // MARK: 英語対応

    private func hasJapanese(_ s: String) -> Bool {
        s.unicodeScalars.contains { (0x3040...0x30FF).contains($0.value) || (0x4E00...0x9FFF).contains($0.value) || (0xFF00...0xFFEF).contains($0.value) }
    }

    private func allTexts(_ c: CaseFile) -> [String] {
        [c.title, c.intro, c.explanation] + c.coach + c.slots + c.places.map(\.name)
            + c.persons.flatMap { [$0.name, $0.role] } + c.items.flatMap { [$0.text, $0.label ?? ""] }
    }

    /// 365 日分で、日本語と英語の論理構造が完全に一致し、英語の文に日本語・未置換プレースホルダーが混ざらない
    func testEnglishDailyParityAndCleanliness() {
        let start = DateKey.days(DateKey.epoch)
        var bad = 0, whoLies = 0, fallback = 0
        for d in 0..<365 {
            let key = DateKey.key(fromDays: start + d)
            let logic = DailyGenerator.generateLogic(dateKey: key).logic
            let ja = CaseRenderer(language: .ja).render(logic)
            let en = CaseRenderer(language: .en).render(logic)
            XCTAssertEqual(ja.persons.map(\.id), en.persons.map(\.id), key)
            XCTAssertEqual(ja.places.map(\.id), en.places.map(\.id), key)
            XCTAssertEqual(ja.slots.count, en.slots.count, key)
            XCTAssertEqual(ja.culprit, en.culprit, key)
            XCTAssertEqual(ja.items.count, en.items.count, key)
            for (a, b) in zip(ja.items, en.items) {
                if a.id != b.id || a.kind != b.kind || a.speaker != b.speaker || a.hidden != b.hidden || a.claims != b.claims { bad += 1 }
            }
            for t in allTexts(en) {
                if hasJapanese(t) || t.contains("{") || t.contains("}") || t.contains("%@") || t.contains("..") { bad += 1; print("BAD EN TEXT \(key): \(t)") }
            }
            XCTAssertTrue(CaseValidator.validate(en), key)
            XCTAssertFalse(en.explanation.isEmpty, key)
            // 証拠の文面：ログインと読める語・場所に合わない前置詞・「pairs of」始まりの見出しが無い
            for i in en.items where i.kind == .clue {
                let t = i.text, l = i.label ?? ""
                if t.contains("logged") || t.contains("at the roof") || t.contains("at the deck") || t.contains("used in the") && t.hasPrefix("Only one car")
                    || l.contains("pairs of") || l.contains("pair of") { bad += 1; print("BAD CLUE \(key): \(l) / \(t)") }
            }
            // 犯行時刻（時間帯ラベル）を intro に書かない
            for slot in en.slots where en.intro.contains(slot) { bad += 1 }
            for slot in ja.slots where ja.intro.contains(slot) { bad += 1 }
            // 「どちらが嘘？」型の解説の根拠（代わりの文面になる割合を測る）
            if ja.explanation.contains("両立しない") {
                whoLies += 1
                if ja.explanation.contains("ほかの証言や証拠と合うのは") { fallback += 1 }
                XCTAssertTrue(en.explanation.contains("can't both be true"), key)
            }
        }
        print("WHOLIES explanations=\(whoLies) fallback=\(fallback)")
        try? "explanations=\(whoLies) fallback=\(fallback)".write(toFile: NSTemporaryDirectory() + "wholies.txt", atomically: true, encoding: .utf8)
        XCTAssertEqual(bad, 0)
        XCTAssertLessThan(Double(fallback) / Double(max(whoLies, 1)), 0.40)
    }

    /// キャッシュは言語ごと：英語の画面に日本語の事件を返さない
    func testCacheIsPerLanguage() {
        let key = "2026-12-19"
        let en = DailyGenerator.cached(dateKey: key, language: .en).caseFile
        let ja = DailyGenerator.cached(dateKey: key, language: .ja).caseFile
        XCTAssertFalse(hasJapanese(en.intro))
        XCTAssertTrue(hasJapanese(ja.intro))
        XCTAssertEqual(DailyGenerator.cached(dateKey: key, language: .en).caseFile, en)
    }

    func testEnglishChapter1OverlayCoversAllIDs() throws {
        let enURL = try XCTUnwrap(Bundle(for: CaseLoaderToken.self).url(forResource: "chapter1.en", withExtension: "json")
                                  ?? Bundle.main.url(forResource: "chapter1.en", withExtension: "json"))
        let overlay = try JSONDecoder().decode(ChapterEnglish.self, from: Data(contentsOf: enURL))
        let ja = try chapter()
        XCTAssertEqual(Set(overlay.cases.keys), Set(ja.cases.map(\.id)))
        for c in ja.cases {
            let t = try XCTUnwrap(overlay.cases[c.id], c.id)
            XCTAssertEqual(Set(t.places.keys), Set(c.places.map(\.id)), c.id)
            XCTAssertEqual(Set(t.persons.keys), Set(c.persons.map(\.id)), c.id)
            XCTAssertEqual(Set(t.items.keys), Set(c.items.map(\.id)), c.id)
            XCTAssertEqual(t.slots.count, c.slots.count, c.id)
            for i in c.items where i.kind == .clue { XCTAssertNotNil(t.items[i.id]?.label, "\(c.id)/\(i.id)") }
        }
        let en = overlay.apply(to: ja)
        for (a, b) in zip(ja.cases, en.cases) {
            XCTAssertEqual(a.culprit, b.culprit)
            XCTAssertEqual(a.items.map(\.claims), b.items.map(\.claims))
            XCTAssertEqual(a.items.map(\.hidden), b.items.map(\.hidden))
            XCTAssertTrue(CaseValidator.validate(b), b.id)
            for t in allTexts(b) { XCTAssertFalse(hasJapanese(t), "\(b.id): \(t)") }
        }
    }

    func testEnglishShareTextAndStrings() {
        XCTAssertEqual(ShareText.daily(number: 12, solved: true, seconds: 43, asks: 1, stars: 3, streak: 7, language: .en),
                       "Who's Lying? #12\n🕵️ Solved in 0:43\n🔍 Questions 1/3\n⭐⭐⭐\n🔥 7-day streak\nhttps://changch223.github.io/claudebestgame/#d=12")
        XCTAssertEqual(ShareText.daily(number: 12, solved: false, seconds: 43, asks: 1, stars: 0, streak: 0, language: .en),
                       "Who's Lying? #12\n❌ Unsolved\n🔍 Questions 1/3\nhttps://changch223.github.io/claudebestgame/#d=12")
        XCTAssertEqual(AppLanguage.tr("決め手", language: .en), "PROOF")
        XCTAssertEqual(AppLanguage.tr("決め手", language: .ja), "決め手")
        XCTAssertEqual(DateKey.display("2026-12-19", language: .en), "Sat, Dec 19")
    }

    func testEnglishObjectPhrases() {
        // 物の種類ごとの文面（n = 1 / 2）
        for t in EnglishTheme.all {
            for p in t.places {
                for n in [1, 2] {
                    let text = p.object.countText(n: n, at: p.at, the: p.the, slot: "9–10 p.m.")
                    XCTAssertTrue(text.hasSuffix("."), text)
                    XCTAssertFalse(text.contains("logged"), text)
                    XCTAssertFalse(text.contains("pairs of pairs"), text)
                }
                XCTAssertFalse(p.object.label(at: p.at).hasPrefix(p.name.prefix(1).uppercased() + p.name.dropFirst() + " pair"))
            }
        }
        let p = EnglishTheme.all[3].places[3]  // parking lot
        XCTAssertEqual(p.object.countText(n: 1, at: p.at, the: p.the, slot: "8–9 p.m."), "Only one car in the parking lot, 8–9 p.m.")
        let jewel = EnglishTheme.all[2].places[3]
        XCTAssertEqual(jewel.object.countText(n: 2, at: jewel.at, the: jewel.the, slot: "8–9 p.m."), "2 people entered the jewel room, 8–9 p.m.")
        XCTAssertEqual(EnglishTheme.all[0].places[3].object.label(at: "in the storage room"), "Gloves in the storage room")
    }

    /// fr・ko・zh などは英語、ja は日本語に解決される（アプリ名の言語）
    func testBundleLocalizationFallsBackToEnglish() throws {
        let bundle = try XCTUnwrap(Bundle(identifier: "CHIA.ClaudeBestGame"))
        XCTAssertEqual(bundle.developmentLocalization, "en")
        for lang in ["fr", "ko", "zh-Hans", "de"] {
            XCTAssertEqual(Bundle.preferredLocalizations(from: bundle.localizations, forPreferences: [lang]).first, "en", lang)
        }
        XCTAssertEqual(Bundle.preferredLocalizations(from: bundle.localizations, forPreferences: ["ja"]).first, "ja")
        let en = try XCTUnwrap(bundle.path(forResource: "en", ofType: "lproj").flatMap(Bundle.init(path:)))
        XCTAssertEqual(en.localizedString(forKey: "CFBundleDisplayName", value: nil, table: "InfoPlist"), "Who's Lying?")
    }

    func testStars() {
        XCTAssertEqual(Scoring.stars(mistakes: 0, asks: 0, minAsks: 0), 3)
        XCTAssertEqual(Scoring.stars(mistakes: 0, asks: 1, minAsks: 1), 3)
        XCTAssertEqual(Scoring.stars(mistakes: 0, asks: 2, minAsks: 1), 2)
        XCTAssertEqual(Scoring.stars(mistakes: 1, asks: 2, minAsks: 1), 1)
        XCTAssertEqual(Scoring.stars(mistakes: 2, asks: 3, minAsks: 0), 1)
    }

    func testStreak() {
        let solved: Set<String> = ["2026-12-14", "2026-12-15", "2026-12-16", "2026-12-12"]
        XCTAssertEqual(Streak.current(solvedKeys: solved, today: "2026-12-16"), 3)
        XCTAssertEqual(Streak.current(solvedKeys: solved, today: "2026-12-17"), 3) // 今日未挑戦なら昨日から
        XCTAssertEqual(Streak.current(solvedKeys: solved, today: "2026-12-18"), 0)
        XCTAssertEqual(Streak.current(solvedKeys: [], today: "2026-12-18"), 0)
        // 今日の記録があれば今日から数える。今日が失敗なら 0
        let recorded = solved.union(["2026-12-17"])
        XCTAssertEqual(Streak.current(solvedKeys: solved, recordedKeys: recorded, today: "2026-12-17"), 0)
        XCTAssertEqual(Streak.current(solvedKeys: solved.union(["2026-12-17"]), recordedKeys: recorded, today: "2026-12-17"), 4)
    }

    func testShareText() {
        XCTAssertEqual(ShareText.daily(number: 12, solved: true, seconds: 43, asks: 1, stars: 3, streak: 7, language: .ja),
                       "ウソつきは誰だ？ #12\n🕵️ 解決 0:43\n🔍 聞き込み 1/3\n⭐⭐⭐\n🔥 7日連続\nhttps://changch223.github.io/claudebestgame/#d=12")
        XCTAssertEqual(ShareText.daily(number: 12, solved: false, seconds: 43, asks: 1, stars: 0, streak: 0, language: .ja),
                       "ウソつきは誰だ？ #12\n❌ 迷宮入り\n🔍 聞き込み 1/3\nhttps://changch223.github.io/claudebestgame/#d=12")
    }

    // MARK: 永続化

    func testProgressStore() throws {
        let ctx = ModelContext(ProgressStore.makeInMemoryContainer())
        ProgressStore.recordChapter(ctx, caseID: "1-1", solved: false, stars: 0, seconds: 30)
        ProgressStore.recordChapter(ctx, caseID: "1-1", solved: true, stars: 2, seconds: 50)
        ProgressStore.recordChapter(ctx, caseID: "1-1", solved: true, stars: 3, seconds: 40)
        let r = try XCTUnwrap(try ctx.fetch(FetchDescriptor<CaseResult>()).first)
        XCTAssertEqual(r.attempts, 3)
        XCTAssertEqual(r.bestStars, 3)
        XCTAssertEqual(r.bestSeconds, 40)
        XCTAssertTrue(ProgressStore.recordDaily(ctx, dateKey: "2026-12-17", solved: false, stars: 0, seconds: 10, asks: 0, mistakes: 3))
        XCTAssertFalse(ProgressStore.recordDaily(ctx, dateKey: "2026-12-17", solved: true, stars: 3, seconds: 10, asks: 0, mistakes: 0))
        XCTAssertEqual(ProgressStore.dailyResult(ctx, dateKey: "2026-12-17")?.solved, false)
    }
}

private final class CaseLoaderToken {}
