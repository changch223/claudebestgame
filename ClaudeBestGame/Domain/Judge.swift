import Foundation

nonisolated enum MissReason: Equatable, Sendable {
    case noConflict       // 矛盾していない
    case wrongLiar        // 「どちらが嘘？」で外した
    case unexpected       // 妥当な事件では起こらない
    case wrongCulprit     // 最後の「犯人は誰？」で外した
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

    // MARK: 嘘つきが複数いる事件

    enum MultiVerdict: Equatable, Sendable {
        case miss(MissReason)
        /// この人の嘘を見抜いた
        case exposed(String)
        case askWhoLies(personA: String, personB: String)
        /// もう見抜いた人の証言。減点しない
        case alreadyKnown
    }

    static func judgeMulti(_ a: Item, _ b: Item, found: Set<String>, solver: Solver) -> MultiVerdict {
        guard solver.pairConflicts(a, b) else { return .miss(.noConflict) }
        let speakers = [a, b].filter { $0.kind == .statement }.compactMap(\.speaker)
        // 相手が誰でも同じ返事をする（返事の違いから嘘つきがわからないように）
        if speakers.contains(where: found.contains) { return .alreadyKnown }
        let unique = Set(speakers)
        if unique.count == 1, let s = unique.first {
            return solver.caseFile.liars.contains(s) ? .exposed(s) : .miss(.unexpected)
        }
        guard speakers.count == 2 else { return .miss(.unexpected) }
        return .askWhoLies(personA: speakers[0], personB: speakers[1])
    }

    static func resolveMultiChoice(_ chosen: String, in c: CaseFile) -> MultiVerdict {
        c.liars.contains(chosen) ? .exposed(chosen) : .miss(.wrongLiar)
    }

    /// 「どちらが嘘？」の回答
    static func resolveChoice(_ chosen: String, in c: CaseFile) -> Verdict {
        chosen == c.culprit ? .solved(.pickedLiar) : .miss(.wrongLiar)
    }
}
