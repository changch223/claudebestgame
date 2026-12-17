import Foundation

/// 口調。人物ごとに乱数で決め、役割（犯人かどうか）とは独立。
nonisolated enum Tone: Int, CaseIterable, Sendable {
    case polite   // 〜です／〜ました
    case casual   // 〜だよ／〜してた
    case butler   // 〜でございます／〜しとりました
    case youth    // 〜っす

    /// テーマ・役職に合わない口調は使わない
    func isAllowed(theme: ThemePack, role: String) -> Bool {
        switch self {
        case .polite, .casual: return true
        case .butler: return theme.name != "学校"
        case .youth: return !["執事", "社長秘書", "船長", "弁護士"].contains(role)
        }
    }
}

/// 文章テンプレートの型（言語に依存しない）
nonisolated enum PhraseKind: String, CaseIterable, Sendable {
    case atSelf    // 自分の居場所
    case together  // 誰かと一緒
    case alone     // 誰にも会っていない
    case saw       // 見かけた
    case notAt     // 他人が来ていない
}

/// 1 つの文。place は logic 内の場所 index、other は人物 index。
nonisolated struct Phrase: Equatable, Sendable {
    var kind: PhraseKind
    var slot: Int
    var place: Int?
    var other: Int?
}

nonisolated enum ClueSpec: Equatable, Sendable {
    case count(place: Int, slot: Int, n: Int)
    case zero(place: Int, slot: Int)
    case log(person: Int, place: Int, slot: Int)
}

nonisolated struct ItemSpec: Sendable {
    var id: String
    var speaker: Int?          // statement の話者（人物 index）
    var hidden: Bool
    var claims: [Claim]
    var phrases: [Phrase]      // statement の文
    var clue: ClueSpec?        // clue の内容
}

/// 言語に依存しない事件。人物は名前プールの index、場所はテーマの場所 index で持つ。
nonisolated struct DailyLogic: Sendable {
    static let personIDs = ["A", "B", "C", "D"]

    var dateKey: String
    var themeIndex: Int
    var nameIdx: [Int]
    var roleIdx: [Int]
    var placeIdx: [Int]        // 場所（local 順）→ テーマの場所 index
    var slotCount: Int
    var tones: [Tone]
    var culprit: Int
    var crimeSlot: Int
    var crimePlace: Int        // local index
    var truth: [[Int]]         // truth[slot][person] = local place
    var specs: [ItemSpec]

    var personCount: Int { nameIdx.count }
    func placeID(_ local: Int) -> String { "pl\(placeIdx[local])" }

    /// 論理だけの CaseFile（名前・文章は空）。Solver / Validator はこれで動く
    func skeleton() -> CaseFile {
        let persons = (0..<personCount).map { Person(id: Self.personIDs[$0], name: "", role: "") }
        let places = (0..<placeIdx.count).map { Place(id: placeID($0), name: "") }
        let items = specs.map { s in
            Item(id: s.id, kind: s.clue == nil ? .statement : .clue,
                 speaker: s.speaker.map { Self.personIDs[$0] }, text: "", hidden: s.hidden, claims: s.claims)
        }
        return CaseFile(id: "daily-\(dateKey)", index: DateKey.number(dateKey), title: "", intro: "",
                        slots: (0..<slotCount).map { "s\($0)" }, places: places, persons: persons,
                        items: items, culprit: Self.personIDs[culprit], explanation: "")
    }
}
