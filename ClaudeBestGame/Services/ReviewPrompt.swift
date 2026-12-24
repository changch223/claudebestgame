import Foundation

/// レビュー依頼の条件：ミスなしで解いた・通算 3 件目以降・同じバージョンで 1 回だけ
enum ReviewPrompt {
    static let versionKey = "reviewPromptVersion"

    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    static func shouldAsk(solved: Bool, mistakes: Int, totalSolved: Int, version: String, askedVersion: String?) -> Bool {
        solved && mistakes == 0 && totalSolved >= 3 && askedVersion != version
    }
}
