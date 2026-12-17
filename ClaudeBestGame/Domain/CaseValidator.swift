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
        if !out.isEmpty { return out }

        let solver = Solver(c)
        let culprits = solver.consistentCulprits(items: c.items)
        if culprits != [c.culprit] { out.append("犯人候補が \(culprits)（期待 [\(c.culprit)]）") }
        if !solver.innocentWorldExists() { out.append("犯人以外の証言と証拠を同時に満たす World が無い") }
        if solver.proofPairs().isEmpty { out.append("決め手となる組が無い") }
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
