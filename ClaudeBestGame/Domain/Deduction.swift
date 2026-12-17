import Foundation

/// 部分情報からの推理。Solver 本体は変えず、公開 API だけで組み立てる。
nonisolated enum Deduction {
    /// 開示済みの情報だけで成り立つ犯人仮説。
    /// 仮説 h が成り立つ ⇔ 証拠がすべて真・h 以外の開示済み statement がすべて真・
    /// （h の開示済み statement に偽がある、または h に未開示の statement がある）World が存在する。
    static func plausibleCulprits(_ file: CaseFile, solver: Solver, revealed: [Item]) -> [String] {
        let revealedIDs = Set(revealed.map(\.id))
        return file.persons.map(\.id).filter { h in
            let hasUnrevealed = file.items.contains { $0.kind == .statement && $0.speaker == h && !revealedIDs.contains($0.id) }
            if hasUnrevealed {
                // 常に偽のダミー statement を足して「h に偽がある」条件を満たし、残りの制約だけを検査する
                let dummy = Item(id: "dummy-\(h)", kind: .statement, speaker: h, text: "",
                                 claims: [Claim(type: .at, person: h, place: "__none__", slot: 0)])
                return solver.isConsistent(h, items: revealed + [dummy])
            }
            return solver.isConsistent(h, items: revealed)
        }
    }

    /// 決め手が「証拠との組」か「犯人の自己矛盾」か（＝どちらが嘘かの当てずっぽうが要らない）
    static func isDecisive(_ file: CaseFile, _ p: ProofPair) -> Bool {
        guard let a = file.item(p.a), let b = file.item(p.b) else { return false }
        if a.kind == .clue || b.kind == .clue { return true }
        return file.isCulpritStatement(a) && file.isCulpritStatement(b)
    }

    /// 最小の開示集合のうち、次のどれかを満たすものがあるか：
    /// (a) その中に証拠との組／自己矛盾の組の決め手がある
    /// (b) その時点の情報だけで犯人が一意に決まる
    /// 満たさない事件は、最小の聞き込みで星3を狙うと「2人から当てずっぽう」になる。
    static func isFairlySolvable(_ file: CaseFile, solver: Solver? = nil) -> Bool {
        let solver = solver ?? Solver(file)
        guard let minAsks = solver.minAsks() else { return false }
        let visible = file.items.filter { !$0.hidden }
        let hidden = file.items.filter { $0.hidden }
        for subset in combinations(hidden, minAsks) {
            let revealed = visible + subset
            let proofs = solver.proofPairs(revealed: revealed)
            if proofs.isEmpty { continue }
            if proofs.contains(where: { isDecisive(file, $0) }) { return true }
            if plausibleCulprits(file, solver: solver, revealed: revealed) == [file.culprit] { return true }
        }
        return false
    }

    static func combinations<T>(_ items: [T], _ k: Int) -> [[T]] {
        if k == 0 { return [[]] }
        if items.count < k { return [] }
        var out: [[T]] = []
        for i in 0...(items.count - k) {
            for rest in combinations(Array(items[(i + 1)...]), k - 1) { out.append([items[i]] + rest) }
        }
        return out
    }
}
