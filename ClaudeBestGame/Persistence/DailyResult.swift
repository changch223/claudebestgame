import Foundation
import SwiftData

@Model
final class DailyResult {
    @Attribute(.unique) var dateKey: String
    var number: Int
    var solved: Bool
    var stars: Int
    var seconds: Int
    var asks: Int
    var mistakes: Int
    /// 実際に結んだ決め手の Item ID（解決時のみ）
    var proofA: String?
    var proofB: String?
    /// 解いた日（端末の日付）。nil は当日扱い（v2.0 のデータ）
    var playedOn: String?

    init(dateKey: String, number: Int, solved: Bool, stars: Int, seconds: Int, asks: Int, mistakes: Int, proofA: String? = nil, proofB: String? = nil,
         playedOn: String? = nil) {
        self.dateKey = dateKey
        self.number = number
        self.solved = solved
        self.stars = stars
        self.seconds = seconds
        self.asks = asks
        self.mistakes = mistakes
        self.proofA = proofA
        self.proofB = proofB
        self.playedOn = playedOn
    }
}

extension DailyResult {
    /// その日のうちに解いたか（過去の事件として後から解いたものは連続日数に数えない）
    var playedOnTime: Bool { playedOn == nil || playedOn == dateKey }
}

extension Streak {
    /// 連続日数はここだけで計算する
    static func current(results: [DailyResult], today: String) -> Int {
        let onTime = results.filter(\.playedOnTime)
        return current(solvedKeys: Set(onTime.filter(\.solved).map(\.dateKey)),
                       recordedKeys: Set(onTime.map(\.dateKey)), today: today)
    }
}
