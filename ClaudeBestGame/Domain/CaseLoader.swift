import Foundation

private final class BundleToken {}

nonisolated struct Chapter: Codable, Sendable {
    var chapter: Int
    var title: String
    var cases: [CaseFile]
}

/// 英語版の上書き表（事件 ID・人物 ID・場所 ID・Item ID をキーにする）
nonisolated struct ChapterEnglish: Decodable, Sendable {
    struct PersonText: Decodable, Sendable { var name: String; var role: String }
    struct ItemText: Decodable, Sendable { var text: String; var label: String? }
    struct CaseText: Decodable, Sendable {
        var title: String
        var intro: String
        var coach: [String]?
        var slots: [String]
        var places: [String: String]
        var persons: [String: PersonText]
        var items: [String: ItemText]
        var explanation: String
    }
    var chapter: Int
    var title: String
    var cases: [String: CaseText]

    /// 日本語の正本に英語の文章を重ねる。論理（claims・hidden・culprit）は変えない
    func apply(to chapter: Chapter) -> Chapter {
        var out = chapter
        out.title = title
        out.cases = chapter.cases.map { c in
            guard let t = cases[c.id] else { return c }
            var c = c
            c.title = t.title
            c.intro = t.intro
            c.coach = t.coach ?? c.coach
            c.slots = t.slots
            c.places = c.places.map { Place(id: $0.id, name: t.places[$0.id] ?? $0.name) }
            c.persons = c.persons.map {
                guard let p = t.persons[$0.id] else { return $0 }
                return Person(id: $0.id, name: p.name, role: p.role, face: $0.face)
            }
            c.items = c.items.map {
                guard let i = t.items[$0.id] else { return $0 }
                var item = $0
                item.text = i.text
                if let l = i.label { item.label = l }
                return item
            }
            c.explanation = t.explanation
            return c
        }
        return out
    }
}

enum CaseLoader {
    static let chapterNumbers = 1...5

    static func data(_ name: String) -> Data? {
        let bundle = Bundle(for: BundleToken.self)
        let url = bundle.url(forResource: name, withExtension: "json")
            ?? bundle.url(forResource: name, withExtension: "json", subdirectory: "Cases")
        return url.flatMap { try? Data(contentsOf: $0) }
    }

    static func loadChapter(_ number: Int, language: CaseLanguage = AppLanguage.current) -> Chapter? {
        guard let ja = data("chapter\(number)"), let chapter = decode(ja) else { return nil }
        guard language == .en, let en = data("chapter\(number).en"),
              let overlay = try? JSONDecoder().decode(ChapterEnglish.self, from: en) else { return chapter }
        return overlay.apply(to: chapter)
    }

    static func loadChapters(language: CaseLanguage = AppLanguage.current) -> [Chapter] {
        chapterNumbers.compactMap { loadChapter($0, language: language) }
    }

    nonisolated static func decode(_ data: Data) -> Chapter? {
        try? JSONDecoder().decode(Chapter.self, from: data)
    }
}
