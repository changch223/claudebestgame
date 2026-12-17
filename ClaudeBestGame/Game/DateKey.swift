import Foundation

/// "yyyy-MM-dd" のキーと、タイムゾーン非依存の日付計算。
nonisolated enum DateKey {
    static let epoch = "2026-12-01"

    /// 端末の暦法（和暦・仏暦など）に関わらず、西暦（グレゴリオ暦）で計算する。
    /// タイムゾーンだけ渡された Calendar のものを使う。
    static func key(for date: Date, calendar: Calendar = .current) -> String {
        var greg = Calendar(identifier: .gregorian)
        greg.timeZone = calendar.timeZone
        let c = greg.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 1970, c.month ?? 1, c.day ?? 1)
    }

    /// 端末の今日。DEBUG ビルドだけ `-UITestDate yyyy-MM-dd` で固定できる
    static func today() -> String {
        if let fixed = DebugFlags.fixedDate { return fixed }
        return key(for: .now)
    }

    static func parse(_ key: String) -> (y: Int, m: Int, d: Int)? {
        let p = key.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return (p[0], p[1], p[2])
    }

    /// 1970-01-01 からの日数（Howard Hinnant の days_from_civil）
    static func days(_ key: String) -> Int {
        guard let (y0, m, d) = parse(key) else { return 0 }
        let y = m <= 2 ? y0 - 1 : y0
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let doy = (153 * (m + (m > 2 ? -3 : 9)) + 2) / 5 + d - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146097 + doe - 719468
    }

    static func key(fromDays z0: Int) -> String {
        let z = z0 + 719468
        let era = (z >= 0 ? z : z - 146096) / 146097
        let doe = z - era * 146097
        let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
        let y = yoe + era * 400
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let d = doy - (153 * mp + 2) / 5 + 1
        let m = mp + (mp < 10 ? 3 : -9)
        return String(format: "%04d-%02d-%02d", m <= 2 ? y + 1 : y, m, d)
    }

    /// 2026-12-01 を #1 とした通し番号
    static func number(_ key: String) -> Int { days(key) - days(epoch) + 1 }

    /// 0 = 月 ... 6 = 日
    static func weekday(_ key: String) -> Int {
        ((days(key) + 3) % 7 + 7) % 7
    }

    static func previous(_ key: String) -> String { DateKey.key(fromDays: days(key) - 1) }

    /// 表示用の日付（ロケール追従）。タイムゾーンに依存しないよう UTC の正午で組み立てる
    static func display(_ key: String, language: CaseLanguage = AppLanguage.current) -> String {
        let date = Date(timeIntervalSince1970: Double(days(key)) * 86_400 + 43_200)
        let f = DateFormatter()
        f.locale = Locale(identifier: language.rawValue)
        f.timeZone = TimeZone(identifier: "UTC")
        f.setLocalizedDateFormatFromTemplate("MMMdE")
        return f.string(from: date)
    }
}

/// 曜日ごとの難度
nonisolated struct DailyDifficulty: Equatable, Sendable {
    var persons: Int
    var places: Int
    var slots: Int
    var stars: Int

    static func forDate(_ key: String) -> DailyDifficulty {
        switch DateKey.weekday(key) {
        case 0...3: return DailyDifficulty(persons: 3, places: 3, slots: 1, stars: 1)
        case 4: return DailyDifficulty(persons: 4, places: 4, slots: 1, stars: 2)
        default: return DailyDifficulty(persons: 4, places: 4, slots: 2, stars: 3)
        }
    }
}
