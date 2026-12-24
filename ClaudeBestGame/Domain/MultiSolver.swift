import Foundation

/// 嘘つきが複数いる事件のソルバー。single でも使える（既存 Solver との突き合わせ用）。
///
/// claim は必ず 1 つの slot に閉じる。証言が偽 ⇔ どれかの claim が偽 なので、
/// slot ごとに「偽の claim を言わせられる人のビット集合」を求め、slot 間は OR で合成すれば厳密に判定できる。
nonisolated final class MultiSolver {
    let caseFile: CaseFile
    let pairSolver: Solver
    private let assignments: [[String: String]]

    init(_ caseFile: CaseFile) {
        self.caseFile = caseFile
        pairSolver = Solver(caseFile)
        var all: [[String: String]] = [[:]]
        for p in caseFile.persons {
            all = all.flatMap { a in caseFile.places.map { pl in var b = a; b[p.id] = pl.id; return b } }
        }
        assignments = all
    }

    // MARK: 仮説

    func allHypotheses() -> [Hypothesis] {
        let ids = caseFile.persons.map(\.id)
        return Deduction.combinations(ids, caseFile.liars.count).flatMap { s -> [Hypothesis] in
            caseFile.rule.asksCulprit
                ? s.map { Hypothesis(liars: Set(s), culprit: $0) }
                : [Hypothesis(liars: Set(s), culprit: nil)]
        }
    }

    var answer: Hypothesis {
        Hypothesis(liars: Set(caseFile.liars), culprit: caseFile.rule.asksCulprit ? caseFile.culprit : nil)
    }

    /// 開示済みの情報だけで仮説が成り立つか。
    /// 未開示の証言が残っている人は「そこで事実と違うことを言う」可能性があるので、偽の条件を満たしたとみなす。
    func isConsistent(_ h: Hypothesis, revealed: [Item]) -> Bool {
        let liars = h.liars.sorted()
        let bit = Dictionary(uniqueKeysWithValues: liars.enumerated().map { ($1, 1 << $0) })
        let full = (1 << liars.count) - 1
        let shown = Set(revealed.map(\.id))
        var start = 0
        for item in caseFile.items where item.kind == .statement && !shown.contains(item.id) {
            if let s = item.speaker, let b = bit[s] { start |= b }
        }

        var masks: Set<Int> = [start]
        for slot in 0..<max(1, caseFile.slots.count) {
            var required: [Claim] = []
            var falsifiable: [(Int, Claim)] = []
            for item in revealed {
                let claims = item.claims.filter { $0.slot == slot }
                if item.kind == .statement, let s = item.speaker, let b = bit[s] {
                    for c in claims {
                        falsifiable.append((b, c))
                        if caseFile.rule == .mistake, s != h.culprit, c.type == .at, c.person == s { required.append(c) }
                    }
                } else {
                    required += claims
                }
            }
            var here: Set<Int> = []
            for a in assignments {
                if let scene = caseFile.scene, scene.slot == slot, let c = h.culprit {
                    let present = a.filter { $0.value == scene.place }.map(\.key)
                    if present != [c] { continue }
                }
                guard required.allSatisfy({ $0.holds(in: a) }) else { continue }
                var m = 0
                for (b, c) in falsifiable where m & b == 0 && !c.holds(in: a) { m |= b }
                here.insert(m)
            }
            if here.isEmpty { return false }
            var next: Set<Int> = []
            for x in masks { for y in here { next.insert(x | y) } }
            masks = next
        }
        return masks.contains(full)
    }

    func hypotheses(revealed: [Item]) -> [Hypothesis] {
        allHypotheses().filter { isConsistent($0, revealed: revealed) }
    }

    // MARK: 決め手

    /// その人の嘘を直接示す組：本人の証言 ↔ 証拠・本人の別の証言・本当のことを言う人の証言
    func proofs(of liar: String, revealed: [Item]) -> [ProofPair] {
        var out: [ProofPair] = []
        for (i, a) in revealed.enumerated() {
            for b in revealed[(i + 1)...] {
                let mine = [a, b].filter { $0.kind == .statement && $0.speaker == liar }
                guard !mine.isEmpty else { continue }
                let othersLie = [a, b].contains { (x: Item) -> Bool in
                    guard x.kind == .statement, let s = x.speaker, s != liar else { return false }
                    return caseFile.liars.contains(s)
                }
                if !othersLie, pairSolver.pairConflicts(a, b) { out.append(ProofPair(a: a.id, b: b.id)) }
            }
        }
        return out
    }

    func hasAllProofs(revealed: [Item]) -> Bool {
        caseFile.liars.allSatisfy { !proofs(of: $0, revealed: revealed).isEmpty }
    }

    /// 全員分の決め手がそろう最小の聞き込み数
    func minAsks() -> Int? {
        let visible = caseFile.items.filter { !$0.hidden }, hidden = caseFile.items.filter(\.hidden)
        return (0...hidden.count).first { k in
            Deduction.combinations(hidden, k).contains { hasAllProofs(revealed: visible + $0) }
        }
    }

    /// 最小の聞き込みで、決め手がそろい、かつ論理だけで答えが 1 つに決まるか
    func isFairlySolvable() -> Bool {
        guard let k = minAsks(), k <= 3 else { return false }
        let visible = caseFile.items.filter { !$0.hidden }, hidden = caseFile.items.filter(\.hidden)
        return Deduction.combinations(hidden, k).contains { extra in
            let shown = visible + extra
            return hasAllProofs(revealed: shown) && hypotheses(revealed: shown) == [answer]
        }
    }
}
