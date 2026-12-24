// ウィジェット用の事前計算データを書き出す（拡張の中で事件を生成しない）。使い方: tools/widget-data/run.sh
// 1 行 = 1 日。一言は「番号 % 人数」の人の最初の証言。犯人かどうかは見ない。
import Foundation
struct Row: Codable { var f: [[Int]]; var who: Int; var ja: String; var en: String; var tja: String; var ten: String }
let count = 730
var rows = [Row?](repeating: nil, count: count)
let lock = NSLock()
DispatchQueue.concurrentPerform(iterations: count) { i in
    let key = DateKey.key(fromDays: DateKey.days(DateKey.epoch) + i)
    let logic = DailyGenerator.generateLogic(dateKey: key).logic
    let ja = CaseRenderer(language: .ja).render(logic), en = CaseRenderer(language: .en).render(logic)
    let who = (i + 1) % ja.persons.count
    func line(_ c: CaseFile) -> String { c.items.first { $0.speaker == c.persons[who].id && !$0.hidden }?.text ?? "" }
    let r = Row(f: ja.faces.map { [$0.hair, $0.accessory, $0.skin, $0.top] }, who: who, ja: line(ja), en: line(en), tja: ja.title, ten: en.title)
    lock.lock(); rows[i] = r; lock.unlock()
}
let e = JSONEncoder(); e.outputFormatting = [.sortedKeys]
try! e.encode(rows.map { $0! }).write(to: URL(fileURLWithPath: "ClaudeBestGameWidget/widget-daily.json"))
print("ok", count)
