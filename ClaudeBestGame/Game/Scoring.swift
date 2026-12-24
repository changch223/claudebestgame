import Foundation

nonisolated enum Scoring {
    /// 解決時の星。3 − ミス数 − (聞き込み数 > minAsks ? 1 : 0)、最低 1。
    static func stars(mistakes: Int, asks: Int, minAsks: Int) -> Int {
        max(1, 3 - mistakes - (asks > minAsks ? 1 : 0))
    }

    static func timeString(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

nonisolated enum Streak {
    /// 今日の記録があれば今日から（失敗なら 0）、なければ昨日から遡って solved が続く日数
    static func current(solvedKeys: Set<String>, recordedKeys: Set<String>? = nil, today: String) -> Int {
        let recorded = recordedKeys ?? solvedKeys
        var day = recorded.contains(today) ? today : DateKey.previous(today)
        var n = 0
        while solvedKeys.contains(day) {
            n += 1
            day = DateKey.previous(day)
        }
        return n
    }
}

nonisolated enum ShareText {
    static func daily(number: Int, solved: Bool, seconds: Int, asks: Int, stars: Int, streak: Int,
                      language: CaseLanguage = AppLanguage.current) -> String {
        var lines = [AppLanguage.tr("ウソつきは誰だ？ #%lld", language: language, number)]
        lines += result(solved: solved, seconds: seconds, asks: asks, stars: stars, language: language)
        if streak > 0 { lines.append(AppLanguage.tr("🔥 %lld日連続", language: language, streak)) }
        lines.append(CustomCase.siteURL + "#d=\(number)")
        return lines.joined(separator: "\n")
    }

    /// 本編。リンクはサイトのトップ
    static func chapter(_ chapter: Int, index: Int, solved: Bool, seconds: Int, asks: Int, stars: Int,
                        language: CaseLanguage = AppLanguage.current) -> String {
        var lines = [AppLanguage.tr("ウソつきは誰だ？ 第%lld章 第%lld事件", language: language, chapter, index)]
        lines += result(solved: solved, seconds: seconds, asks: asks, stars: stars, language: language)
        lines.append(CustomCase.siteURL)
        return lines.joined(separator: "\n")
    }

    /// 作った事件を送る
    static func custom(_ c: CustomCase, title: String, language: CaseLanguage = AppLanguage.current) -> String {
        [AppLanguage.tr("ウソつきは誰だ？「%@」", language: language, title),
         AppLanguage.tr("この中に、嘘つきがひとり。", language: language),
         c.link].joined(separator: "\n")
    }

    private static func result(solved: Bool, seconds: Int, asks: Int, stars: Int, language: CaseLanguage) -> [String] {
        var lines = [solved
            ? AppLanguage.tr("🕵️ 解決 %@", language: language, Scoring.timeString(seconds))
            : AppLanguage.tr("❌ 迷宮入り", language: language)]
        lines.append(AppLanguage.tr("🔍 聞き込み %lld/3", language: language, asks))
        if solved { lines.append(String(repeating: "⭐", count: stars)) }
        return lines
    }
}
