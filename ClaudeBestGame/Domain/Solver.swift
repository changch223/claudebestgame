import Foundation

nonisolated struct ProofPair: Hashable, Sendable {
    var a: String
    var b: String
}

/// 事件ごとの論理ソルバー。
/// slot ごとに閉じた Item は「その slot の全割り当て（最大 4^4=256 通り）」に対する真理値表を作り、
/// slot 間は独立として扱う（World 全列挙をしない）。複数 slot にまたがる Item がある場合のみ直積で検査する。
nonisolated final class Solver {
    let caseFile: CaseFile
    /// 1 slot 分の全割り当て（person → place）
    private let assignments: [[String: String]]
    private var tables: [String: Table] = [:]
    private var conflictCache: [String: Bool] = [:]

    private struct Table {
        /// 単一 slot に閉じるなら slot 番号。複数 slot にまたがるなら nil
        var slot: Int?
        var truth: [Bool]
    }

    init(_ caseFile: CaseFile) {
        self.caseFile = caseFile
        let persons = caseFile.persons.map(\.id)
        let places = caseFile.places.map(\.id)
        var result: [[String: String]] = []
        if !persons.isEmpty && !places.isEmpty {
            var counter = [Int](repeating: 0, count: persons.count)
            while true {
                var a: [String: String] = [:]
                for (i, p) in persons.enumerated() { a[p] = places[counter[i]] }
                result.append(a)
                var k = 0
                while k < counter.count {
                    counter[k] += 1
                    if counter[k] < places.count { break }
                    counter[k] = 0
                    k += 1
                }
                if k == counter.count { break }
            }
        }
        assignments = result
    }

    private var slotCount: Int { max(1, caseFile.slots.count) }

    private func table(_ item: Item) -> Table {
        if let t = tables[item.id] { return t }
        let slots = Set(item.claims.map(\.slot))
        let t: Table
        if slots.count <= 1 {
            let s = slots.first ?? 0
            t = Table(slot: s, truth: assignments.map { a in item.claims.allSatisfy { $0.holds(in: a) } })
        } else {
            t = Table(slot: nil, truth: [])
        }
        tables[item.id] = t
        return t
    }

    /// required がすべて真で、（requireFalse なら）anyFalse のどれかが偽になる World が存在するか
    private func exists(required: [Item], anyFalse: [Item], requireFalse: Bool) -> Bool {
        let reqTables = required.map { table($0) }
        let falseTables = anyFalse.map { table($0) }
        let allSingle = reqTables.allSatisfy { $0.slot != nil } && falseTables.allSatisfy { $0.slot != nil }

        // slot ごとの候補割り当て（その slot に閉じた required で枝刈り）
        var candidates: [[Int]] = []
        for s in 0..<slotCount {
            var idx = Array(assignments.indices)
            for t in reqTables where t.slot == s {
                idx = idx.filter { t.truth[$0] }
            }
            if idx.isEmpty { return false }
            candidates.append(idx)
        }

        if allSingle {
            if !requireFalse { return true }
            for t in falseTables {
                guard let s = t.slot, s < candidates.count else { continue }
                if candidates[s].contains(where: { !t.truth[$0] }) { return true }
            }
            return false
        }

        // 一般形: slot 間の直積
        let multiRequired = zip(required, reqTables).filter { $0.1.slot == nil }.map(\.0)
        var chosen = [Int](repeating: 0, count: slotCount)
        func dfs(_ s: Int) -> Bool {
            if s == slotCount {
                let world = World(slots: chosen.map { assignments[$0] })
                if !multiRequired.allSatisfy({ $0.isTrue(in: world) }) { return false }
                if requireFalse { return anyFalse.contains { !$0.isTrue(in: world) } }
                return true
            }
            for i in candidates[s] {
                chosen[s] = i
                if dfs(s + 1) { return true }
            }
            return false
        }
        return dfs(0)
    }

    // MARK: - 公開 API

    /// h を犯人と仮定したとき矛盾しない World があるか
    func isConsistent(_ hypothesis: String, items: [Item]) -> Bool {
        let required = items.filter { $0.kind == .clue || $0.speaker != hypothesis }
        let liar = items.filter { $0.kind == .statement && $0.speaker == hypothesis }
        if liar.isEmpty { return false }
        return exists(required: required, anyFalse: liar, requireFalse: true)
    }

    func consistentCulprits(items: [Item]) -> [String] {
        caseFile.persons.map(\.id).filter { isConsistent($0, items: items) }
    }

    /// 2 つが同時に真になる World が無ければ true
    func pairConflicts(_ a: Item, _ b: Item) -> Bool {
        let key = a.id < b.id ? "\(a.id)|\(b.id)" : "\(b.id)|\(a.id)"
        if let c = conflictCache[key] { return c }
        let r = !exists(required: [a, b], anyFalse: [], requireFalse: false)
        conflictCache[key] = r
        return r
    }

    /// 開示済みのうち、conflict かつ少なくとも一方が犯人の statement である組
    func proofPairs(revealed: [Item]) -> [ProofPair] {
        var out: [ProofPair] = []
        for i in 0..<revealed.count {
            for j in (i + 1)..<max(revealed.count, i + 1) {
                let a = revealed[i], b = revealed[j]
                guard caseFile.isCulpritStatement(a) || caseFile.isCulpritStatement(b) else { continue }
                if pairConflicts(a, b) { out.append(ProofPair(a: a.id, b: b.id)) }
            }
        }
        return out
    }

    func proofPairs() -> [ProofPair] { proofPairs(revealed: caseFile.items) }

    /// proofPairs が 1 つ以上できる最小の開示数。
    /// 「伏せ Item の部分集合の総当たり」と等価：各証明ペアに必要な開示数（ペア内の伏せ数）の最小値。
    func minAsks() -> Int? {
        let byID = Dictionary(uniqueKeysWithValues: caseFile.items.map { ($0.id, $0) })
        let costs = proofPairs().compactMap { p -> Int? in
            guard let a = byID[p.a], let b = byID[p.b] else { return nil }
            return (a.hidden ? 1 : 0) + (b.hidden ? 1 : 0)
        }
        return costs.min()
    }

    /// 全 Item の World が（犯人以外の statement と clue について）存在するか
    func innocentWorldExists() -> Bool {
        let required = caseFile.items.filter { $0.kind == .clue || $0.speaker != caseFile.culprit }
        return exists(required: required, anyFalse: [], requireFalse: false)
    }
}
