import Foundation

/// 事件の文章の言語。日本語以外の端末はすべて英語。
nonisolated enum CaseLanguage: String, Sendable {
    case ja, en
}

private final class LanguageBundleToken {}

/// アプリの表示言語。日本語端末なら日本語、それ以外はすべて英語。
nonisolated enum AppLanguage {
    static var current: CaseLanguage {
        (Locale.preferredLanguages.first ?? "en").hasPrefix("ja") ? .ja : .en
    }

    static var locale: Locale { Locale(identifier: current.rawValue) }

    /// 文字列カタログの翻訳を引く（コード側で組み立てる文字列用）。
    /// キーは日本語（ソース言語）。見つからなければキーをそのまま返す。
    static func tr(_ key: String, language: CaseLanguage = AppLanguage.current) -> String {
        let main = Bundle(for: LanguageBundleToken.self)
        guard let path = main.path(forResource: language.rawValue, ofType: "lproj"),
              let bundle = Bundle(path: path) else { return key }
        return bundle.localizedString(forKey: key, value: key, table: nil)
    }

    static func tr(_ key: String, language: CaseLanguage = AppLanguage.current, _ args: CVarArg...) -> String {
        String(format: tr(key, language: language), locale: Locale(identifier: language.rawValue), arguments: args)
    }

    /// 証言の引用。日本語は『…』、英語は “…”。
    static func quote(_ text: String, language: CaseLanguage = AppLanguage.current) -> String {
        language == .ja ? "『\(text)』" : "\u{201C}\(text)\u{201D}"
    }
}
