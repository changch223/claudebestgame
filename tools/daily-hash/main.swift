// デイリーの「論理」を固定するためのハッシュを出力する（v1 生成器の凍結確認用）
// 使い方: tools/daily-hash/run.sh 365
import Foundation
import CryptoKit

func canonical(_ l: DailyLogic) -> String {
    let e = JSONEncoder(); e.outputFormatting = [.sortedKeys]
    let items = l.specs.map { s in
        "\(s.id)|\(s.speaker ?? -1)|\(s.hidden)|" + String(data: try! e.encode(s.claims), encoding: .utf8)!
            + "|" + s.phrases.map { "\($0.kind.rawValue),\($0.slot),\($0.place ?? -1),\($0.other ?? -1)" }.joined(separator: ";")
    }
    return ["\(l.dateKey)|\(l.themeIndex)|\(l.nameIdx)|\(l.roleIdx)|\(l.placeIdx)|\(l.slotCount)|\(l.tones.map(\.rawValue))|\(l.culprit)|\(l.crimeSlot)|\(l.crimePlace)|\(l.truth)"]
        .appending(items).joined(separator: "\n")
}
extension Array { func appending(_ o: [Element]) -> [Element] { self + o } }

let count = Int(CommandLine.arguments.dropFirst().first ?? "365") ?? 365
var out = [String](repeating: "", count: count)
let lock = NSLock()
DispatchQueue.concurrentPerform(iterations: count) { i in
    let key = DateKey.key(fromDays: DateKey.days(DateKey.epoch) + i)
    let h = SHA256.hash(data: Data(canonical(DailyGenerator.generateLogic(dateKey: key).logic).utf8))
        .prefix(8).map { String(format: "%02x", $0) }.joined()
    lock.lock(); out[i] = "\(i + 1) \(key) \(h)"; lock.unlock()
}
print(out.joined(separator: "\n"))
