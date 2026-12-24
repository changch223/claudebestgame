import Foundation

/// 作った事件（リンクのペイロードだけを持つ）。既存の SwiftData のモデルには触れず、UserDefaults に置く。
/// 解いた結果は記録しない。
enum CustomStore {
    static let key = "customCases"
    static let limit = 50

    static func all(_ defaults: UserDefaults = .standard) -> [String] {
        defaults.stringArray(forKey: key) ?? []
    }

    /// 新しい順。同じ事件は先頭に移すだけ
    static func add(_ payload: String, to defaults: UserDefaults = .standard) {
        var list = all(defaults).filter { $0 != payload }
        list.insert(payload, at: 0)
        defaults.set(Array(list.prefix(limit)), forKey: key)
    }

    static func remove(_ payload: String, from defaults: UserDefaults = .standard) {
        defaults.set(all(defaults).filter { $0 != payload }, forKey: key)
    }
}
