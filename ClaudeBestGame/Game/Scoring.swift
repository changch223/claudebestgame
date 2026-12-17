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
    static func daily(number: Int, solved: Bool, seconds: Int, asks: Int, stars: Int, streak: Int) -> String {
        var lines = ["ウソつきは誰だ？ #\(number)"]
        lines.append(solved ? "🕵️ 解決 \(Scoring.timeString(seconds))" : "❌ 迷宮入り")
        lines.append("🔍 聞き込み \(asks)/3")
        if solved { lines.append(String(repeating: "⭐", count: stars)) }
        if streak > 0 { lines.append("🔥 \(streak)日連続") }
        return lines.joined(separator: "\n")
    }
}
