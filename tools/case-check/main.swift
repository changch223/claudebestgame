// 章データを Swift の Validator で検査する（Python の検査とは独立）。使い方: tools/case-check/run.sh
import Foundation
for n in 1...5 {
    let url = URL(fileURLWithPath: "ClaudeBestGame/Resources/Cases/chapter\(n).json")
    guard let d = try? Data(contentsOf: url), let ch = CaseLoader.decode(d) else { print("chapter\(n) 読めない"); exit(1) }
    for c in ch.cases {
        let p = CaseValidator.problems(c)
        let m = c.rule == .single ? Solver(c).minAsks() : MultiSolver(c).minAsks()
        print(c.id, c.title, c.rule.rawValue, "asks", m ?? -1, p.isEmpty ? "OK" : "NG \(p)")
        if c.rule == .single {   // 新旧ソルバーの一致
            let new = MultiSolver(c).hypotheses(revealed: c.items).map { $0.liars.first! }
            if new != Solver(c).consistentCulprits(items: c.items) { print("  新旧不一致", new) }
        }
    }
}
