import Foundation

/// 原子命題の種類。すべて 1 つの slot に閉じる。
nonisolated enum ClaimType: String, Codable, Sendable {
    case at, notAt, together, alone, count
}

nonisolated struct Claim: Codable, Hashable, Sendable {
    var type: ClaimType
    var person: String?
    var place: String?
    var other: String?
    var slot: Int
    var n: Int?

    init(type: ClaimType, person: String? = nil, place: String? = nil, other: String? = nil, slot: Int = 0, n: Int? = nil) {
        self.type = type
        self.person = person
        self.place = place
        self.other = other
        self.slot = slot
        self.n = n
    }

    /// 1 つの slot の割り当て（person → place）に対する真偽。
    /// Solver・テストともにこの 1 実装だけを使う。
    func holds(in assignment: [String: String]) -> Bool {
        switch type {
        case .at:
            guard let person, let place else { return false }
            return assignment[person] == place
        case .notAt:
            guard let person, let place else { return false }
            guard let here = assignment[person] else { return false }
            return here != place
        case .together:
            guard let person, let other, let a = assignment[person], let b = assignment[other] else { return false }
            return a == b
        case .alone:
            guard let person, let here = assignment[person] else { return false }
            return !assignment.contains { $0.key != person && $0.value == here }
        case .count:
            guard let place, let n else { return false }
            return assignment.values.filter { $0 == place }.count == n
        }
    }
}

/// 世界 = 各 slot で各 person がちょうど 1 つの place にいる割り当て。
nonisolated struct World: Sendable {
    /// slots[s][personID] = placeID
    var slots: [[String: String]]

    init(slots: [[String: String]]) {
        self.slots = slots
    }

    func holds(_ claim: Claim) -> Bool {
        guard claim.slot >= 0, claim.slot < slots.count else { return false }
        return claim.holds(in: slots[claim.slot])
    }
}
