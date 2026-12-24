import Foundation

nonisolated struct Place: Codable, Hashable, Sendable {
    var id: String
    var name: String
}

nonisolated struct Person: Codable, Hashable, Sendable, Identifiable {
    var id: String
    var name: String
    var role: String
    /// 本編だけの顔の指定。日替わり・作った事件は nil（名前と役職から決める）
    var face: FaceSpec? = nil
}

nonisolated enum ItemKind: String, Codable, Sendable {
    case statement, clue
}

/// 画面上のカード 1 枚 = 結べる単位。真偽 = 全 claim の AND（空なら常に真）。
nonisolated struct Item: Codable, Hashable, Sendable, Identifiable {
    var id: String
    var kind: ItemKind
    var speaker: String?
    var label: String?
    var text: String
    var hidden: Bool
    var claims: [Claim]

    init(id: String, kind: ItemKind, speaker: String? = nil, label: String? = nil, text: String, hidden: Bool = false, claims: [Claim] = []) {
        self.id = id
        self.kind = kind
        self.speaker = speaker
        self.label = label
        self.text = text
        self.hidden = hidden
        self.claims = claims
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        kind = try c.decode(ItemKind.self, forKey: .kind)
        speaker = try c.decodeIfPresent(String.self, forKey: .speaker)
        label = try c.decodeIfPresent(String.self, forKey: .label)
        text = try c.decode(String.self, forKey: .text)
        hidden = try c.decodeIfPresent(Bool.self, forKey: .hidden) ?? false
        claims = try c.decodeIfPresent([Claim].self, forKey: .claims) ?? []
    }

    func isTrue(in world: World) -> Bool {
        claims.allSatisfy { world.holds($0) }
    }
}

nonisolated struct CaseFile: Codable, Hashable, Sendable, Identifiable {
    var id: String
    var index: Int
    var title: String
    var intro: String
    var coach: [String]
    var slots: [String]
    var places: [Place]
    var persons: [Person]
    var items: [Item]
    var culprit: String
    var explanation: String
    var rule: CaseRule
    /// 事実と違う証言をする人の全員（犯人を含む）
    var liars: [String]
    var scene: CrimeScene?

    init(id: String, index: Int, title: String, intro: String, coach: [String] = [], slots: [String], places: [Place], persons: [Person], items: [Item], culprit: String, explanation: String,
         rule: CaseRule = .single, liars: [String]? = nil, scene: CrimeScene? = nil) {
        self.rule = rule
        self.liars = liars ?? [culprit]
        self.scene = scene
        self.id = id
        self.index = index
        self.title = title
        self.intro = intro
        self.coach = coach
        self.slots = slots
        self.places = places
        self.persons = persons
        self.items = items
        self.culprit = culprit
        self.explanation = explanation
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        index = try c.decodeIfPresent(Int.self, forKey: .index) ?? 0
        title = try c.decode(String.self, forKey: .title)
        intro = try c.decode(String.self, forKey: .intro)
        coach = try c.decodeIfPresent([String].self, forKey: .coach) ?? []
        slots = try c.decode([String].self, forKey: .slots)
        places = try c.decode([Place].self, forKey: .places)
        persons = try c.decode([Person].self, forKey: .persons)
        items = try c.decode([Item].self, forKey: .items)
        culprit = try c.decode(String.self, forKey: .culprit)
        explanation = try c.decode(String.self, forKey: .explanation)
        rule = try c.decodeIfPresent(CaseRule.self, forKey: .rule) ?? .single
        liars = try c.decodeIfPresent([String].self, forKey: .liars) ?? [culprit]
        scene = try c.decodeIfPresent(CrimeScene.self, forKey: .scene)
    }

    func person(_ id: String?) -> Person? { persons.first { $0.id == id } }
    func item(_ id: String) -> Item? { items.first { $0.id == id } }
    func placeName(_ id: String) -> String { places.first { $0.id == id }?.name ?? id }

    /// 犯人の statement か
    func isCulpritStatement(_ item: Item) -> Bool {
        item.kind == .statement && item.speaker == culprit
    }

    /// 事実と違うことを言う人の statement か
    func isLiarStatement(_ item: Item) -> Bool {
        item.kind == .statement && liars.contains(item.speaker ?? "")
    }
}

nonisolated extension CaseFile {
    /// persons と同じ順。全員に指定があればそれを使う
    var faces: [FaceSpec] {
        let given = persons.compactMap(\.face)
        return given.count == persons.count ? given : FaceSpec.cast(persons.map { ($0.name, $0.role) })
    }
}
