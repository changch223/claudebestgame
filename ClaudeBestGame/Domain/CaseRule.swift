import Foundation

/// 事件の規則。JSON に無ければ single。
nonisolated enum CaseRule: String, Codable, Sendable, CaseIterable {
    /// 犯人だけが嘘をつく
    case single
    /// 嘘つきは 2 人。ふたりとも犯人
    case accomplices
    /// 犯人のほかに、誰かをかばって嘘をつく人がいる
    case whiteLie
    /// 犯人のほかに、勘違いしている人がいる（自分がいた場所だけは正しく話す）
    case mistake

    /// 全員の嘘を見抜いたあとに「犯人は誰？」を聞くか
    var asksCulprit: Bool { self == .whiteLie || self == .mistake }
}

/// 犯行の場所と時間帯
nonisolated struct CrimeScene: Codable, Hashable, Sendable {
    var place: String
    var slot: Int
}

/// 「誰が事実と違うことを言い、誰が犯人か」の仮説
nonisolated struct Hypothesis: Hashable, Sendable {
    var liars: Set<String>
    /// accomplices では nil（全員が犯人）
    var culprit: String?
}
