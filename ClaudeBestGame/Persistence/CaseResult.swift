import Foundation
import SwiftData

@Model
final class CaseResult {
    @Attribute(.unique) var caseID: String
    var solved: Bool
    var bestStars: Int
    var bestSeconds: Int
    var attempts: Int

    init(caseID: String, solved: Bool = false, bestStars: Int = 0, bestSeconds: Int = 0, attempts: Int = 0) {
        self.caseID = caseID
        self.solved = solved
        self.bestStars = bestStars
        self.bestSeconds = bestSeconds
        self.attempts = attempts
    }
}
