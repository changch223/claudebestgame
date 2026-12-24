import Foundation

nonisolated enum CaseValidator {
    /// 問題点の一覧（空なら妥当）
    static func problems(_ c: CaseFile) -> [String] {
        var out: [String] = []
        let personIDs = Set(c.persons.map(\.id))
        let placeIDs = Set(c.places.map(\.id))

        // 参照整合性
        if !personIDs.contains(c.culprit) { out.append("culprit \(c.culprit) が未定義") }
        for item in c.items {
            if item.kind == .statement {
                guard let s = item.speaker, personIDs.contains(s) else {
                    out.append("\(item.id): speaker が未定義")
                    continue
                }
            }
            for cl in item.claims {
                if let missing = missingField(cl) { out.append("\(item.id): \(cl.type.rawValue) に \(missing) が無い") }
                if cl.slot < 0 || cl.slot >= c.slots.count { out.append("\(item.id): slot \(cl.slot) が未定義") }
                if let p = cl.person, !personIDs.contains(p) { out.append("\(item.id): person \(p) が未定義") }
                if let p = cl.other, !personIDs.contains(p) { out.append("\(item.id): other \(p) が未定義") }
                if let p = cl.place, !placeIDs.contains(p) { out.append("\(item.id): place \(p) が未定義") }
            }
        }
        if c.rule != .single { out += multiReferenceProblems(c) }
        if !out.isEmpty { return out }
        if c.rule != .single { return multiProblems(c) }

        let solver = Solver(c)
        let culprits = solver.consistentCulprits(items: c.items)
        if culprits != [c.culprit] { out.append("犯人候補が \(culprits)（期待 [\(c.culprit)]）") }
        if !solver.innocentWorldExists() { out.append("犯人以外の証言と証拠を同時に満たす World が無い") }
        if solver.proofPairs().isEmpty { out.append("決め手となる組が無い") }
        return out
    }

    private static func multiReferenceProblems(_ c: CaseFile) -> [String] {
        var out: [String] = []
        let personIDs = Set(c.persons.map(\.id))
        if c.liars.count < 2 || Set(c.liars).count != c.liars.count { out.append("liars は重複なしで 2 人以上") }
        if !c.liars.contains(c.culprit) { out.append("liars に犯人がいない") }
        if !Set(c.liars).isSubset(of: personIDs) { out.append("liars に未定義の人物") }
        if c.rule.asksCulprit {
            if let s = c.scene {
                if !c.places.contains(where: { $0.id == s.place }) || !c.slots.indices.contains(s.slot) { out.append("scene が未定義の場所か時間帯") }
            } else { out.append("scene が無い") }
        }
        return out
    }

    private static func multiProblems(_ c: CaseFile) -> [String] {
        var out: [String] = []
        let solver = MultiSolver(c)
        let found = solver.hypotheses(revealed: c.items)
        if found != [solver.answer] { out.append("成り立つ仮説が \(found.map { "\($0.liars.sorted())/\($0.culprit ?? "-")" })") }
        for l in c.liars where solver.proofs(of: l, revealed: c.items).isEmpty { out.append("\(l) の嘘を示す組が無い") }
        if out.isEmpty, !solver.isFairlySolvable() { out.append("最小の聞き込みで答えが 1 つに決まらない") }
        return out
    }

    /// claim の型ごとの必須フィールドの欠落
    static func missingField(_ c: Claim) -> String? {
        switch c.type {
        case .at, .notAt:
            if c.person == nil { return "person" }
            if c.place == nil { return "place" }
        case .together:
            if c.person == nil { return "person" }
            if c.other == nil { return "other" }
        case .alone:
            if c.person == nil { return "person" }
        case .count:
            if c.place == nil { return "place" }
            if c.n == nil { return "n" }
        }
        return nil
    }

    static func validate(_ c: CaseFile) -> Bool { problems(c).isEmpty }
}
