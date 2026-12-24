// デイリー事件を Web 版（docs/daily/N.json）に書き出し、custom.json を Solver と突き合わせる。
// 使い方: tools/web-export/run.sh [件数(既定 400)]
import Foundation

struct FaceOut: Encodable { var hair, accessory, skin, top: Int }
extension FaceOut { init(_ f: FaceSpec) { self.init(hair: f.hair, accessory: f.accessory, skin: f.skin, top: f.top) } }
struct PersonOut: Encodable { var id: String; var face: FaceOut }
struct TextOut: Encodable { var label: String?; var text: String }
struct LangOut: Encodable {
    var title, intro: String
    var names, roles: [String: String]
    var items: [String: TextOut]
    var why: String
    /// 結んだ組ごとの解説。キーは「嘘つきの証言|相手」。アプリの ResultView.explanation と同じ呼び方で作る
    var whys: [String: String]
}
struct ItemOut: Encodable {
    var id: String
    var by: String?
    var hidden: Bool
    // by は証拠のとき null を明示する
    enum K: String, CodingKey { case id, by, hidden }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: K.self)
        try c.encode(id, forKey: .id); try c.encode(by, forKey: .by); try c.encode(hidden, forKey: .hidden)
    }
}
struct DayOut: Encodable {
    var n: Int
    var date: String
    var stars, minAsks: Int
    var liar: String
    var conflicts: [[String]]
    var persons: [PersonOut]
    var ja, en: LangOut
    var items: [ItemOut]
}

func whys(_ f: CaseFile, _ pairs: [[String]], _ language: CaseLanguage) -> [String: String] {
    let renderer = CaseRenderer(language: language)
    var out: [String: String] = [:]
    for p in pairs {
        // 本人どうしの矛盾は結んだ順で文が変わるので、両方の順を作る
        for (x, y) in [(p[0], p[1]), (p[1], p[0])] {
            guard let a = f.item(x), let b = f.item(y), f.isCulpritStatement(a) else { continue }
            out["\(x)|\(y)"] = renderer.explanation(f, liar: a, other: b)
        }
    }
    return out
}

func langOut(_ f: CaseFile, _ pairs: [[String]], _ language: CaseLanguage) -> LangOut {
    LangOut(title: f.title, intro: f.intro,
            names: Dictionary(uniqueKeysWithValues: f.persons.map { ($0.id, $0.name) }),
            roles: Dictionary(uniqueKeysWithValues: f.persons.map { ($0.id, $0.role) }),
            items: Dictionary(uniqueKeysWithValues: f.items.map { ($0.id, TextOut(label: $0.label, text: $0.text)) }),
            why: f.explanation,
            whys: whys(f, pairs, language))
}

func conflicts(_ f: CaseFile, _ solver: Solver) -> [[String]] {
    var out: [[String]] = []
    for i in f.items.indices {
        for j in (i + 1)..<max(f.items.count, i + 1) where solver.pairConflicts(f.items[i], f.items[j]) {
            out.append([f.items[i].id, f.items[j].id])
        }
    }
    return out
}

// MARK: custom.json の検査（型の conflicts / minAsks が Solver と一致するか）

struct CustomFile: Decodable {
    struct Scene: Decodable { var places: [[String: String]] }
    struct Pattern: Decodable {
        struct It: Decodable { var id: String; var by: String?; var hidden: Bool; var claims: [Claim] }
        var minAsks: Int
        var conflicts: [[String]]
        var items: [It]
    }
    var scenes: [Scene]
    var patterns: [Pattern]
}

func checkCustom(_ path: String) throws {
    let custom = try JSONDecoder().decode(CustomFile.self, from: Data(contentsOf: URL(fileURLWithPath: path)))
    var errors: [String] = []
    for (k, p) in custom.patterns.enumerated() {
        let items = p.items.map {
            Item(id: $0.id, kind: $0.by == nil ? .clue : .statement, speaker: $0.by, text: "", hidden: $0.hidden, claims: $0.claims)
        }
        let f = CaseFile(id: "custom-\(k)", index: 0, title: "", intro: "", slots: [""],
                         places: (0..<4).map { Place(id: "P\($0)", name: "") },
                         persons: ["L", "X", "Y"].map { Person(id: $0, name: "", role: "") },
                         items: items, culprit: "L", explanation: "")
        let solver = Solver(f)
        let norm: ([[String]]) -> Set<String> = { Set($0.map { $0.sorted().joined(separator: "-") }) }
        if norm(p.conflicts) != norm(conflicts(f, solver)) { errors.append("pattern \(k) conflicts: json=\(norm(p.conflicts)) solver=\(norm(conflicts(f, solver)))") }
        if solver.minAsks() != p.minAsks { errors.append("pattern \(k) minAsks") }
        if solver.consistentCulprits(items: items) != ["L"] { errors.append("pattern \(k) culprits \(solver.consistentCulprits(items: items))") }
    }
    if !errors.isEmpty { print(errors.joined(separator: "\n")); exit(1) }
    print("custom.json OK: patterns \(custom.patterns.count), scenes \(custom.scenes.count)")
}

// MARK: 顔の照合用（名前の組の JSON [[String]] を読み、FaceSpec.cast の結果を出す）

let args = Array(CommandLine.arguments.dropFirst())
if args.first == "faces" {
    let groups = try JSONDecoder().decode([[String]].self, from: Data(contentsOf: URL(fileURLWithPath: args[1])))
    let out = groups.map { g in FaceSpec.cast(g.map { ($0, "") }).map(FaceOut.init) }
    print(String(data: try JSONEncoder().encode(out), encoding: .utf8)!)
    exit(0)
}

let outDir = args.first ?? "docs"
let count = args.count > 1 ? Int(args[1]) ?? 400 : 400
try FileManager.default.createDirectory(atPath: outDir + "/daily", withIntermediateDirectories: true)

let customSource = "ClaudeBestGame/Resources/Cases/custom.json"
try checkCustom(customSource)
try Data(contentsOf: URL(fileURLWithPath: customSource)).write(to: URL(fileURLWithPath: outDir + "/custom.json"))

DispatchQueue.concurrentPerform(iterations: count) { i in
    let n = i + 1
    let key = DateKey.key(fromDays: DateKey.days(DateKey.epoch) + i)
    let logic = DailyGenerator.generateLogic(dateKey: key).logic
    let ja = CaseRenderer(language: .ja).render(logic)
    let en = CaseRenderer(language: .en).render(logic)
    let solver = Solver(ja)
    let pairs = conflicts(ja, solver)
    let day = DayOut(
        n: n, date: key, stars: DailyDifficulty.forDate(key).stars, minAsks: solver.minAsks() ?? 0,
        liar: ja.culprit, conflicts: pairs,
        // 顔は日英で同じになるよう、日本語の名前と役職から決める
        persons: zip(ja.persons, ja.faces).map { PersonOut(id: $0.0.id, face: FaceOut($0.1)) },
        ja: langOut(ja, pairs, .ja), en: langOut(en, pairs, .en),
        items: ja.items.map { ItemOut(id: $0.id, by: $0.speaker, hidden: $0.hidden) })
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    try! encoder.encode(day).write(to: URL(fileURLWithPath: "\(outDir)/daily/\(n).json"))
}
print("daily: \(count) files -> \(outDir)/daily")
