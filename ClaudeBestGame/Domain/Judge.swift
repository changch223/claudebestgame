import Foundation

nonisolated enum MissReason: Equatable, Sendable {
    case noConflict       // 矛盾していない
    case wrongLiar        // 「どちらが嘘？」で外した
    case unexpected       // 妥当な事件では起こらない
}

nonisolated enum SolveKind: Equatable, Sendable {
    case clue              // 犯人の statement ↔ clue
    case selfContradiction // 犯人の statement ↔ 犯人の別の statement
    case pickedLiar        // 「どちらが嘘？」で当てた
}

nonisolated enum Verdict: Equatable, Sendable {
    case miss(MissReason)
    case solved(SolveKind)
    /// 犯人の statement と犯人以外の statement が矛盾 → 2 人の顔から選ばせる
    case askWhoLies(personA: String, personB: String)
}

nonisolated enum Judge {
    static func judge(_ a: Item, _ b: Item, solver: Solver) -> Verdict {
        guard solver.pairConflicts(a, b) else { return .miss(.noConflict) }
        let c = solver.caseFile
        let aCulprit = c.isCulpritStatement(a)
        let bCulprit = c.isCulpritStatement(b)
        if aCulprit && bCulprit { return .solved(.selfContradiction) }
        if (aCulprit && b.kind == .clue) || (bCulprit && a.kind == .clue) { return .solved(.clue) }
        if aCulprit != bCulprit, a.kind == .statement, b.kind == .statement,
           let sa = a.speaker, let sb = b.speaker {
            return .askWhoLies(personA: sa, personB: sb)
        }
        print("[Judge] unexpected conflict: \(a.id) vs \(b.id) in \(c.id)")
        return .miss(.unexpected)
    }

    /// 「どちらが嘘？」の回答
    static func resolveChoice(_ chosen: String, in c: CaseFile) -> Verdict {
        chosen == c.culprit ? .solved(.pickedLiar) : .miss(.wrongLiar)
    }
}
