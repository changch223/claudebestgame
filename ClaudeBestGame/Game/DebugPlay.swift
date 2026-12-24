#if DEBUG
import Foundation

/// 画面確認用（`-UITestPlay`）。DEBUG ビルドだけ
extension CaseSession {
    func debugPlay(_ mode: String) async {
        let solver = MultiSolver(caseFile)
        func proof(_ liar: String, statementsOnly: Bool = false) -> ProofPair? {
            let all = solver.proofs(of: liar, revealed: caseFile.items)
            func isClue(_ p: ProofPair) -> Bool { [p.a, p.b].contains { caseFile.item($0)?.kind == .clue } }
            return statementsOnly ? all.first { !isClue($0) } : all.first(where: isClue) ?? all.first
        }
        func reveal(_ id: String) {
            guard let item = caseFile.item(id), let speaker = item.speaker else { return }
            while !visibleItems.contains(where: { $0.id == id }), asksLeft > 0, hasHiddenLeft(for: speaker) { ask(person: speaker) }
        }
        switch mode {
        case "ask":
            if let p = caseFile.persons.first(where: { hasHiddenLeft(for: $0.id) }) { ask(person: p.id) }
        case "askall":
            while asksLeft > 0, let p = caseFile.persons.first(where: { hasHiddenLeft(for: $0.id) }) { ask(person: p.id) }
        case "miss":
            let statements = visibleItems.filter { $0.kind == .statement }
            if let clue = visibleItems.first(where: { $0.kind == .clue }),
               let s = statements.first(where: { !solver.pairSolver.pairConflicts($0, clue) }) {
                connect(s.id, clue.id)
            }
        case "choice":
            for l in caseFile.liars {
                if let p = proof(l, statementsOnly: true) { reveal(p.a); reveal(p.b); connect(p.a, p.b); return }
            }
        case "select":
            if let item = visibleItems.first { tap(item.id) }
        case "fail":
            for _ in 0..<CaseSession.maxTrust { await debugPlay("miss"); try? await Task.sleep(for: .seconds(0.3)) }
        case "expose", "culprit", "solve":
            for l in (mode == "expose" ? Array(caseFile.liars.prefix(1)) : caseFile.liars) {
                guard let p = proof(l) else { continue }
                reveal(p.a); reveal(p.b)
                connect(p.a, p.b)
                if pendingChoice != nil { choose(person: l) }
                try? await Task.sleep(for: .seconds(0.3))
            }
            if mode == "solve", caseFile.rule.asksCulprit {
                try? await Task.sleep(for: .seconds(1.2))
                chooseCulprit(caseFile.culprit)
            }
        default:
            break
        }
    }
}
#endif
