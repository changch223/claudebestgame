import Foundation

/// `wholies://today` / `wholies://d/番号` / `wholies://c/ペイロード`
nonisolated enum DeepLink: Equatable, Sendable {
    static let scheme = "wholies"

    case today
    case number(Int)
    case custom(String)

    init?(url: URL) {
        guard url.scheme?.lowercased() == Self.scheme else { return nil }
        let arg = String(url.path().drop(while: { $0 == "/" }))
        switch url.host()?.lowercased() {
        case "today":
            self = .today
        case "d":
            guard let n = Int(arg), n >= 1 else { return nil }
            self = .number(n)
        case "c":
            guard !arg.isEmpty else { return nil }
            self = .custom(arg)
        default:
            return nil
        }
    }
}
