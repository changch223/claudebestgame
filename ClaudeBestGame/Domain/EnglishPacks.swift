import Foundation

/// 英語版のテーマパック。ThemePack.all と同じ順序・同じ index で並べる（論理は index で持つため）。
nonisolated struct EnglishTheme: Sendable {
    struct Place: Sendable {
        var name: String          // "gallery"
        var at: String            // "in the gallery"
        var the: String           // "the gallery"
        var object: EnglishObject
    }

    var loot: String
    var intro: String
    var places: [Place]
    var slots: [String]
    var roles: [String]

    static let namePool = ["Adams", "Brooks", "Carter", "Dalton", "Ellis", "Foster",
                           "Grant", "Hayes", "Irving", "Jensen", "Keller", "Lowe"]

    static let all: [EnglishTheme] = [
        EnglishTheme(
            loot: "The Stolen Painting", intro: "After closing, a painting was stolen from the art museum.",
            places: [
                .init(name: "gallery", at: "in the gallery", the: "the gallery", object: .footprints),
                .init(name: "security room", at: "in the security room", the: "the security room", object: .used("coffee cup", "coffee cups")),
                .init(name: "office", at: "in the office", the: "the office", object: .used("teacup", "teacups")),
                .init(name: "storage room", at: "in the storage room", the: "the storage room", object: .used("pair of gloves", "pairs of gloves")),
            ],
            slots: ["8–9 p.m.", "9–10 p.m."],
            roles: ["Curator", "Security guard", "Cleaner", "Receptionist", "Director"]),
        EnglishTheme(
            loot: "The Swapped Will", intro: "On a rainy night at the old mansion, the will was swapped.",
            places: [
                .init(name: "study", at: "in the study", the: "the study", object: .shoePrints),
                .init(name: "dining room", at: "in the dining room", the: "the dining room", object: .used("plate", "plates")),
                .init(name: "greenhouse", at: "in the greenhouse", the: "the greenhouse", object: .footprints),
                .init(name: "entrance hall", at: "in the entrance hall", the: "the entrance hall", object: .used("umbrella", "umbrellas")),
            ],
            slots: ["9–10 p.m.", "10–11 p.m."],
            roles: ["Butler", "Maid", "Cook", "Gardener", "Lawyer"]),
        EnglishTheme(
            loot: "The Missing Pearl", intro: "During a night cruise, a pearl vanished from the ship's jewel room.",
            places: [
                .init(name: "deck", at: "on the deck", the: "the deck", object: .footprints),
                .init(name: "bar", at: "in the bar", the: "the bar", object: .used("glass", "glasses")),
                .init(name: "engine room", at: "in the engine room", the: "the engine room", object: .used("pair of work gloves", "pairs of work gloves")),
                .init(name: "jewel room", at: "in the jewel room", the: "the jewel room", object: .log("Sensor log")),
            ],
            slots: ["8–9 p.m.", "9–10 p.m."],
            roles: ["Captain", "Bartender", "Engineer", "Passenger", "Ship's doctor"]),
        EnglishTheme(
            loot: "The Opened Safe", intro: "During overtime at the office, the safe was found open.",
            places: [
                .init(name: "CEO's office", at: "in the CEO's office", the: "the CEO's office", object: .log("Entry log")),
                .init(name: "meeting room", at: "in the meeting room", the: "the meeting room", object: .used("handout", "handouts")),
                .init(name: "break room", at: "in the break room", the: "the break room", object: .used("paper cup", "paper cups")),
                .init(name: "parking lot", at: "in the parking lot", the: "the parking lot", object: .used("car", "cars")),
            ],
            slots: ["7–8 p.m.", "8–9 p.m."],
            roles: ["Executive assistant", "Accountant", "Sales rep", "Security guard", "Office manager"]),
        EnglishTheme(
            loot: "The Torn Art Book", intro: "A page was torn out of a rare art book at the school.",
            places: [
                .init(name: "library", at: "in the library", the: "the library", object: .log("Entry log")),
                .init(name: "music room", at: "in the music room", the: "the music room", object: .used("music stand", "music stands")),
                .init(name: "gym", at: "in the gym", the: "the gym", object: .used("pair of indoor shoes", "pairs of indoor shoes")),
                .init(name: "roof", at: "on the roof", the: "the roof", object: .footprints),
            ],
            slots: ["After school", "Around 6 p.m."],
            roles: ["Library club member", "Brass band member", "Soccer club member", "Art club member", "Student council president"]),
    ]
}

/// 数える物の言い回し（助数詞つき）
nonisolated enum EnglishObject: Sendable {
    case used(String, String)   // 単数, 複数
    case footprints
    case shoePrints
    case log(String)

    /// 証拠カードの見出しに使う物の名前
    var label: String {
        switch self {
        case .used(_, let plural): return plural.prefix(1).uppercased() + plural.dropFirst()
        case .footprints: return "Footprints"
        case .shoePrints: return "Shoe prints"
        case .log(let name): return name
        }
    }

    /// 「{n} 〜 used {in the place}, {slot}.」の文
    func countText(n: Int, at placeAt: String, slot: String) -> String {
        let s = EnglishObject.lowerFirst(slot)
        switch self {
        case .used(let one, let many):
            return n == 1 ? "Only one \(one) used \(placeAt), \(s)." : "\(n) \(many) used \(placeAt), \(s)."
        case .footprints:
            return n == 1 ? "Footprints of only one person \(placeAt), \(s)." : "Footprints of \(n) people \(placeAt), \(s)."
        case .shoePrints:
            return n == 1 ? "Shoe prints of only one person \(placeAt), \(s)." : "Shoe prints of \(n) people \(placeAt), \(s)."
        case .log:
            return n == 1 ? "Only one person logged \(placeAt), \(s)." : "\(n) people logged \(placeAt), \(s)."
        }
    }

    static func lowerFirst(_ text: String) -> String {
        guard let f = text.first, f.isUppercase else { return text }
        return f.lowercased() + text.dropFirst()
    }
}
