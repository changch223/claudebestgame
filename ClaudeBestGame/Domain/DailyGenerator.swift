import Foundation

nonisolated struct GeneratedDaily: Sendable {
    var caseFile: CaseFile
    var logic: DailyLogic
    /// 最初から作り直した回数（0 = 1 回目で成功）
    var restarts: Int
}

/// 日付から決定的に事件の「論理」を作る。同じ日付なら全端末・全言語で同じ結果。
/// 文章は CaseRenderer が作る（乱数は使わない）。
nonisolated enum DailyGenerator {
    static let maxRestarts = 200
    static let maxExtraClues = 4
    /// 伏せ証言の「一緒」型の重み（全員共通）。0 にしている理由は報告参照：犯人側だけ採用バイアスで過多になる
    static let hiddenTogetherWeight = 0
    /// 犯人が「同行者を移す」型の嘘をつく割合（現場に触れる確率を犯人以外に近づけるための調整値）
    static let companionLieShare = 0.5
    static let evictLieShare = 0.15

    static func generate(dateKey: String, language: CaseLanguage = AppLanguage.current) -> GeneratedDaily {
        let g = generateLogic(dateKey: dateKey)
        let file = CaseRenderer(language: language).render(g.logic)
        return GeneratedDaily(caseFile: file, logic: g.logic, restarts: g.restarts)
    }

    private static let cacheLock = NSLock()
    nonisolated(unsafe) private static var logicCache: [String: (logic: DailyLogic, restarts: Int)] = [:]
    nonisolated(unsafe) private static var renderedCache: [String: GeneratedDaily] = [:]

    /// 論理は dateKey、描画結果は (言語, dateKey) をキーにメモリへ持つ（生成は数十 ms〜数秒かかることがあるため、呼び出しは別スレッドから）
    static func cached(dateKey: String, language: CaseLanguage = AppLanguage.current) -> GeneratedDaily {
        let renderedKey = "\(language.rawValue)|\(dateKey)"
        cacheLock.lock()
        if let hit = renderedCache[renderedKey] { cacheLock.unlock(); return hit }
        let cachedLogic = logicCache[dateKey]
        cacheLock.unlock()
        let g = cachedLogic ?? generateLogic(dateKey: dateKey)
        let result = GeneratedDaily(caseFile: CaseRenderer(language: language).render(g.logic), logic: g.logic, restarts: g.restarts)
        cacheLock.lock()
        logicCache[dateKey] = g
        renderedCache[renderedKey] = result
        cacheLock.unlock()
        return result
    }

    static func generateLogic(dateKey: String) -> (logic: DailyLogic, restarts: Int) {
        var rng = SplitMix64(seedString: "WhoIsLying|" + dateKey)
        let diff = DailyDifficulty.forDate(dateKey)
        let needAsks = [1, 3, 5, 6].contains(DateKey.weekday(dateKey))
        for attempt in 0..<maxRestarts {
            if let l = attemptOnce(dateKey: dateKey, diff: diff, needAsks: needAsks, rng: &rng) {
                return (l, attempt)
            }
        }
        // 到達しない想定。最後の保険として、妥当になるまで続けて試す。
        for _ in 0..<2000 {
            if let l = attemptOnce(dateKey: dateKey, diff: diff, needAsks: needAsks, rng: &rng) { return (l, maxRestarts) }
        }
        return (build(dateKey: dateKey, diff: diff, rng: &rng).logic, maxRestarts)
    }

    // MARK: - 1 回分の試行

    private static func attemptOnce(dateKey: String, diff: DailyDifficulty, needAsks: Bool, rng: inout SplitMix64) -> DailyLogic? {
        var b = build(dateKey: dateKey, diff: diff, rng: &rng)
        return finalize(&b.logic, pool: b.pool, needAsks: needAsks) ? b.logic : nil
    }

    /// 犯人の伏せ証言だけを開けば proofPairs ができるか
    static func culpritHiddenAloneSolves(_ logic: DailyLogic) -> Bool {
        let file = logic.skeleton()
        let revealed = file.items.filter { !$0.hidden || file.isCulpritStatement($0) }
        return !Solver(file).proofPairs(revealed: revealed).isEmpty
    }

    /// 1 事件の中で口調を重複なしで割り当てる（乱数の順列）。
    /// テーマ・役職に合わない組み合わせは避け、割り当てられなければ重複を 1 組まで許す。
    private static func assignTones(n: Int, theme: ThemePack, roles: [String], rng: inout SplitMix64) -> [Tone] {
        for _ in 0..<30 {
            let perm = Array(rng.shuffled(Tone.allCases).prefix(n))
            if (0..<n).allSatisfy({ perm[$0].isAllowed(theme: theme, role: roles[$0]) }) { return perm }
        }
        for _ in 0..<60 {
            let pick = (0..<n).map { i -> Tone in
                rng.pick(Tone.allCases.filter { $0.isAllowed(theme: theme, role: roles[i]) })
            }
            let counts = Dictionary(grouping: pick, by: { $0 }).values.map(\.count)
            if counts.max()! <= 2 && counts.filter({ $0 == 2 }).count <= 1 { return pick }
        }
        return Array(repeating: .polite, count: n)
    }

    private struct Built {
        var logic: DailyLogic
        var pool: [ItemSpec]
    }

    private static func build(dateKey: String, diff: DailyDifficulty, rng: inout SplitMix64) -> Built {
        let themeIdx = rng.below(ThemePack.all.count)
        let theme = ThemePack.all[themeIdx]
        let n = diff.persons
        let slotCount = diff.slots

        // 場所：犯行現場は必ず含める
        var placeOrder = [theme.crimePlace]
        placeOrder += rng.shuffled(Array(theme.places.indices).filter { $0 != theme.crimePlace })
        let chosenIdx = Array(placeOrder.prefix(diff.places))
        let placeIdx = rng.shuffled(chosenIdx)
        let placeCount = placeIdx.count
        let crimePlace = placeIdx.firstIndex(of: theme.crimePlace)!

        // 人物（名前・役割は index で持つ）と口調
        let nameIdx = Array(rng.shuffled(Array(ThemePack.namePool.indices)).prefix(n))
        let roleIdx = Array(rng.shuffled(Array(theme.roles.indices)).prefix(n))
        let tones = assignTones(n: n, theme: theme, roles: roleIdx.map { theme.roles[$0] }, rng: &rng)

        // 真の World
        let culprit = rng.below(n)
        let crimeSlot = rng.below(slotCount)
        var truth: [[Int]] = (0..<slotCount).map { _ in (0..<n).map { _ in rng.below(placeCount) } }
        truth[crimeSlot][culprit] = crimePlace
        for s in 0..<slotCount {
            var counts = [Int](repeating: 0, count: placeCount)
            truth[s].forEach { counts[$0] += 1 }
            if counts.max()! < 2 {
                let q = (0..<n).first { $0 != culprit }!
                let target = (0..<n).first { $0 != q }!
                truth[s][q] = truth[s][target]
            }
        }
        var logic = DailyLogic(dateKey: dateKey, themeIndex: themeIdx, nameIdx: nameIdx, roleIdx: roleIdx,
                               placeIdx: placeIdx, slotCount: slotCount, tones: tones, culprit: culprit,
                               crimeSlot: crimeSlot, crimePlace: crimePlace, truth: truth, specs: [])
        let ids = DailyLogic.personIDs
        func placeID(_ l: Int) -> String { logic.placeID(l) }
        func at(_ p: Int, _ pl: Int, _ s: Int) -> Claim { Claim(type: .at, person: ids[p], place: placeID(pl), slot: s) }
        func notAt(_ p: Int, _ pl: Int, _ s: Int) -> Claim { Claim(type: .notAt, person: ids[p], place: placeID(pl), slot: s) }
        func together(_ p: Int, _ q: Int, _ s: Int) -> Claim { Claim(type: .together, person: ids[p], other: ids[q], slot: s) }
        func alone(_ p: Int, _ s: Int) -> Claim { Claim(type: .alone, person: ids[p], slot: s) }
        func ph(_ kind: PhraseKind, _ s: Int, place: Int? = nil, other: Int? = nil) -> Phrase {
            Phrase(kind: kind, slot: s, place: place, other: other)
        }

        /// 新しい情報か（表から導けない／同じ日に同じ文面の伏せ証言が無い／犯人は自分の表の証言と矛盾しない）
        func isNew(_ cand: ItemSpec, _ speaker: Int, existing: [ItemSpec]) -> Bool {
            for e in existing where e.speaker != nil && e.phrases == cand.phrases && (e.hidden || e.speaker == speaker) {
                return false
            }
            let visible = existing.filter { $0.speaker == speaker && !$0.hidden }
            var probe: [Item] = visible.enumerated().map { i, v in
                Item(id: "v\(i)", kind: .clue, text: "", claims: v.claims)
            }
            probe.append(Item(id: "probe", kind: .statement, speaker: ids[speaker], text: "", hidden: true, claims: cand.claims))
            var tmp = logic.skeleton()
            tmp.items = probe
            let solver = Solver(tmp)
            if !solver.isConsistent(ids[speaker], items: probe) { return false }
            if speaker == culprit {
                // 自己矛盾の禁止
                for i in 0..<visible.count where solver.pairConflicts(probe[i], probe[probe.count - 1]) { return false }
            }
            return true
        }

        // 役割で分岐するのは「どの World から文を作るか」だけ。
        // 型の候補・重み・選択手順・伏せ証言の有無の確率は全員同一（犯人以外は真の World、犯人は偽の World）。
        let truthWorld = World(slots: truth.map { row in
            Dictionary(uniqueKeysWithValues: (0..<n).map { (ids[$0], placeID(row[$0])) })
        })

        /// 表の証言：自分の居場所 ＋（同じ場所に人がいれば「一緒」／いなければ「誰にも会っていない」）を 1/2 で
        func makeVisible(_ p: Int, _ s: Int, _ world: [[Int]]) -> (phrases: [Phrase], claims: [Claim]) {
            let here = world[s][p]
            let mates = (0..<n).filter { $0 != p && world[s][$0] == here }
            var phrases = [ph(.atSelf, s, place: here)]
            var claims = [at(p, here, s)]
            switch rng.pick([0, mates.isEmpty ? 2 : 1]) {
            case 1:
                let q = rng.pick(mates)
                phrases.append(ph(.together, s, other: q)); claims.append(together(p, q, s))
            case 2:
                phrases.append(ph(.alone, s)); claims.append(alone(p, s))
            default: break
            }
            return (phrases, claims)
        }

        /// 伏せ証言の候補：見かけた／一緒だった（同じ場所に人がいるとき）、来ていない（いない人がいるとき）から一様に
        func makeHidden(_ p: Int, _ world: [[Int]], id: String) -> ItemSpec? {
            let s2 = rng.below(slotCount)
            let here2 = world[s2][p]
            let mates2 = (0..<n).filter { $0 != p && world[s2][$0] == here2 }
            let absent = (0..<n).filter { $0 != p && world[s2][$0] != here2 }
            var kinds: [PhraseKind] = []
            if !mates2.isEmpty { kinds += [.saw] + Array(repeating: .together, count: Self.hiddenTogetherWeight) }
            if !absent.isEmpty { kinds.append(.notAt) }
            if kinds.isEmpty { return nil }
            switch rng.pick(kinds) {
            case .saw:
                let q = rng.pick(mates2)
                return ItemSpec(id: id, speaker: p, hidden: true, claims: [at(p, here2, s2), at(q, here2, s2)],
                                phrases: [ph(.saw, s2, place: here2, other: q)], clue: nil)
            case .together:
                let q = rng.pick(mates2)
                return ItemSpec(id: id, speaker: p, hidden: true, claims: [together(p, q, s2)],
                                phrases: [ph(.together, s2, other: q)], clue: nil)
            default:
                let q = rng.pick(absent)
                return ItemSpec(id: id, speaker: p, hidden: true, claims: [notAt(q, here2, s2)],
                                phrases: [ph(.notAt, s2, place: here2, other: q)], clue: nil)
            }
        }

        var specs: [ItemSpec] = []
        for p in 0..<n {
            let letter = ids[p].lowercased()
            var counter = 0
            func nextID() -> String { counter += 1; return "\(letter)\(counter)" }
            let isCulprit = p == culprit
            var world = truth

            if !isCulprit {
                let s = rng.below(slotCount)
                let v = makeVisible(p, s, truth)
                specs.append(ItemSpec(id: nextID(), speaker: p, hidden: false, claims: v.claims, phrases: v.phrases, clue: nil))
            } else {
                // 偽の World を作り、同じ手順で文を作る。真の World では偽になる文だけ採用する。
                //  ・犯人を別の場所に置く
                //  ・犯人は本当の居場所（現場でもよい）にいたと認めつつ、同じ場所にいなかった人を同行者として移す
                //  ・犯人は本当の居場所にいたと認めつつ、同じ場所にいた人たちをよそへ移す（誰にも会っていない、と言える）
                let s = crimeSlot
                let here = truth[s][p]
                let movable = (0..<n).filter { $0 != p && truth[s][$0] != here }
                let present = (0..<n).filter { $0 != p && truth[s][$0] == here }
                var accepted = false
                for _ in 0..<30 where !accepted {
                    var f = truth
                    let r = Double(rng.below(1000)) / 1000
                    if r < Self.companionLieShare, !movable.isEmpty {
                        f[s][rng.pick(movable)] = here
                    } else if r < Self.companionLieShare + Self.evictLieShare, !present.isEmpty {
                        for q in present { f[s][q] = rng.pick((0..<placeCount).filter { $0 != here }) }
                    } else {
                        f[s][p] = rng.pick((0..<placeCount).filter { $0 != here })
                    }
                    let v = makeVisible(p, s, f)
                    if v.claims.contains(where: { !truthWorld.holds($0) }) {
                        specs.append(ItemSpec(id: nextID(), speaker: p, hidden: false, claims: v.claims, phrases: v.phrases, clue: nil))
                        world = f
                        accepted = true
                    }
                }
                if !accepted {
                    // 到達しない想定の保険：場所だけ偽る
                    let fp = rng.pick((0..<placeCount).filter { $0 != here })
                    world[s][p] = fp
                    specs.append(ItemSpec(id: nextID(), speaker: p, hidden: false, claims: [at(p, fp, s)],
                                          phrases: [ph(.atSelf, s, place: fp)], clue: nil))
                }
            }

            // 伏せ 0〜1（確率も候補も全員同じ。表から導けない新しい情報だけ）
            if rng.chance(0.55) {
                for _ in 0..<6 {
                    guard let cand = makeHidden(p, world, id: nextID()) else { counter -= 1; continue }
                    if isNew(cand, p, existing: specs) { specs.append(cand); break }
                    counter -= 1
                }
            }
        }

        // clue の候補（すべて真）
        var pool: [ItemSpec] = []
        for s in 0..<slotCount {
            for pl in 0..<placeCount {
                let cnt = truth[s].filter { $0 == pl }.count
                if cnt >= 1 {
                    pool.append(ItemSpec(id: "", speaker: nil, hidden: false,
                                         claims: [Claim(type: .count, place: placeID(pl), slot: s, n: cnt)],
                                         phrases: [], clue: .count(place: pl, slot: s, n: cnt)))
                } else {
                    pool.append(ItemSpec(id: "", speaker: nil, hidden: false,
                                         claims: [Claim(type: .count, place: placeID(pl), slot: s, n: 0)],
                                         phrases: [], clue: .zero(place: pl, slot: s)))
                }
            }
            for p in 0..<n {
                pool.append(ItemSpec(id: "", speaker: nil, hidden: false, claims: [at(p, truth[s][p], s)],
                                     phrases: [], clue: .log(person: p, place: truth[s][p], slot: s)))
            }
        }
        pool = rng.shuffled(pool)
        let initial = 1 + rng.below(3)
        var rest: [ItemSpec] = []
        var clueCount = 0
        for (i, c) in pool.enumerated() {
            if i < initial {
                clueCount += 1
                var item = c; item.id = "k\(clueCount)"
                specs.append(item)
            } else {
                rest.append(c)
            }
        }
        logic.specs = specs
        return Built(logic: logic, pool: rest)
    }

    /// Validator を通るまで真の clue を追加（最大 4 回）。採用条件を満たす clue があればそれを選ぶ
    private static func finalize(_ logic: inout DailyLogic, pool: [ItemSpec], needAsks: Bool) -> Bool {
        var pool = pool
        func withClue(_ l: DailyLogic, _ c: ItemSpec) -> DailyLogic {
            var t = l
            var c = c
            c.id = "k\(l.specs.filter { $0.clue != nil }.count + 1)"
            t.specs.append(c)
            return t
        }
        for extra in 0...maxExtraClues {
            if isGood(logic, needAsks: needAsks) { return true }
            if extra == maxExtraClues || pool.isEmpty { break }
            var idx = 0
            for i in pool.indices.prefix(8) where isGood(withClue(logic, pool[i]), needAsks: needAsks) {
                idx = i
                break
            }
            logic = withClue(logic, pool.remove(at: idx))
        }
        return false
    }

    private static func isGood(_ logic: DailyLogic, needAsks: Bool) -> Bool {
        let file = logic.skeleton()
        guard CaseValidator.validate(file) else { return false }
        let solver = Solver(file)
        guard let m = solver.minAsks(), m <= 3 else { return false }
        if needAsks {
            if m < 1 { return false }
            // 聞き込みが必要な日の決め手は、主に犯人以外の伏せ証言（目撃）から生まれるようにする：
            // 最小の開示数で成り立つ決め手のうち、開示する伏せが犯人以外の証言だけのものがあること
            let ok = solver.proofPairs().contains { p in
                guard let a = file.item(p.a), let b = file.item(p.b) else { return false }
                let hidden = [a, b].filter { $0.hidden }
                return hidden.count == m && hidden.allSatisfy { $0.speaker != file.culprit }
            }
            if !ok { return false }
        }
        return Deduction.isFairlySolvable(file, solver: solver)
    }

    // MARK: - 決め手

    static func usesCounting(_ item: Item) -> Bool {
        item.claims.contains { $0.type == .count || $0.type == .alone }
    }

    /// 決め手の候補から 1 組選ぶ。伏せを含まない組 → 人数を数えない組 → 現場の証拠との組 の順に優先
    static func bestProof(_ file: CaseFile, solver: Solver? = nil) -> (Item, Item)? {
        let solver = solver ?? Solver(file)
        let scored: [(Int, Int, Item, Item)] = solver.proofPairs().compactMap { p in
            guard let a = file.item(p.a), let b = file.item(p.b) else { return nil }
            let hidden = (a.hidden ? 1 : 0) + (b.hidden ? 1 : 0)
            let clue = (a.kind == .clue || b.kind == .clue) ? 0 : 1
            // 人数を数える推論が要らない組（同じ人物の居場所どうしの衝突）を優先
            let indirect = (usesCounting(a) || usesCounting(b)) ? 1 : 0
            return (hidden, indirect * 2 + clue, a, b)
        }
        guard let best = scored.min(by: { ($0.0, $0.1) < ($1.0, $1.1) }) else { return nil }
        return (best.2, best.3)
    }
}
