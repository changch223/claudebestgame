import Foundation

private final class BundleToken {}

nonisolated struct Chapter: Codable, Sendable {
    var chapter: Int
    var title: String
    var cases: [CaseFile]
}

enum CaseLoader {
    static func loadChapter1() -> Chapter? {
        let bundle = Bundle(for: BundleToken.self)
        let url = bundle.url(forResource: "chapter1", withExtension: "json")
            ?? bundle.url(forResource: "chapter1", withExtension: "json", subdirectory: "Cases")
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        return decode(data)
    }

    nonisolated static func decode(_ data: Data) -> Chapter? {
        try? JSONDecoder().decode(Chapter.self, from: data)
    }
}
