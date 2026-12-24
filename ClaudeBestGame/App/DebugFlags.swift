import Foundation

/// App Store 用スクリーンショットなどのための起動引数。DEBUG ビルドでだけ効く（Release では常に無効）。
///   -UITestUnlockAll YES   第1章の全事件を解放する
///   -UITestDate 2026-12-19 デイリーの日付を固定する
///   -UITestInMemory YES    保存をインメモリにする
///   -UITestSeedStreak 7    過去 7 日分の解決記録を入れる
///   -UITestPurchased YES   買い切りを購入済みにする
///   -UITestScreen case:2-1 画面を直接開く（case:ID / daily:日付 / record:日付 / custom:ペイロード /
///                          archive / maker / purchase / settings）
///   -UITestPlay solve      開いた事件を自動で進める（ask / expose / solve）
nonisolated enum DebugFlags {
    #if DEBUG
    private static let defaults = UserDefaults.standard
    static var unlockAll: Bool { defaults.bool(forKey: "UITestUnlockAll") }
    static var fixedDate: String? {
        guard let s = defaults.string(forKey: "UITestDate"), DateKey.parse(s) != nil else { return nil }
        return s
    }
    static var inMemory: Bool { defaults.bool(forKey: "UITestInMemory") }
    static var seedStreak: Int { defaults.integer(forKey: "UITestSeedStreak") }
    static var purchased: Bool { defaults.bool(forKey: "UITestPurchased") }
    static var screen: String? { defaults.string(forKey: "UITestScreen") }
    static var play: String? { defaults.string(forKey: "UITestPlay") }
    #else
    static var unlockAll: Bool { false }
    static var fixedDate: String? { nil }
    static var inMemory: Bool { false }
    static var seedStreak: Int { 0 }
    static var purchased: Bool { false }
    static var screen: String? { nil }
    static var play: String? { nil }
    #endif
}
