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

    init(dateKey: String, number: Int, solved: Bool, stars: Int, seconds: Int, asks: Int, mistakes: Int, proofA: String? = nil, proofB: String? = nil) {
        self.dateKey = dateKey
        self.number = number
        self.solved = solved
        self.stars = stars
        self.seconds = seconds
        self.asks = asks
        self.mistakes = mistakes
        self.proofA = proofA
        self.proofB = proofB
    }
}
