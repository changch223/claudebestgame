import Foundation

nonisolated struct ThemePack: Sendable {
    struct ThemePlace: Sendable {
        var name: String
        var object: String
        /// 「{slot}{lead}{object}は{n}{unit}」の lead（"に使われた" など）
        var lead: String
        var unit: String

        init(name: String, object: String, lead: String = "に使われた", unit: String = "つ") {
            self.name = name
            self.object = object
            self.lead = lead
            self.unit = unit
        }

        func countText(slot: String, n: Int) -> String {
            "\(slot)\(lead)\(object)は\(n)\(unit)" + (n == 1 ? "だけ" : "")
        }
    }
    var name: String
    var loot: String           // 事件タイトル
    var intro: String
    var places: [ThemePlace]
    var crimePlace: Int        // places の index
    var slots: [String]
    var roles: [String]

    static let all: [ThemePack] = [
        ThemePack(
            name: "美術館", loot: "盗まれた絵画", intro: "閉館後の美術館で、展示中の絵画が盗まれた。",
            places: [.init(name: "展示室", object: "足あと", lead: "に残った", unit: "人分"), .init(name: "監視室", object: "コーヒーカップ"),
                     .init(name: "事務室", object: "湯のみ"), .init(name: "収蔵庫", object: "手袋", unit: "組")],
            crimePlace: 0, slots: ["20時台", "21時台"],
            roles: ["学芸員", "警備員", "清掃員", "受付", "館長"]),
        ThemePack(
            name: "洋館", loot: "すり替えられた遺言書", intro: "雨の夜の洋館で、遺言書がすり替えられた。",
            places: [.init(name: "書斎", object: "靴あと", lead: "に残った", unit: "足分"), .init(name: "食堂", object: "皿", unit: "枚"),
                     .init(name: "温室", object: "足あと", lead: "に残った", unit: "人分"), .init(name: "玄関ホール", object: "傘", unit: "本")],
            crimePlace: 0, slots: ["21時台", "22時台"],
            roles: ["執事", "メイド", "料理人", "庭師", "弁護士"]),
        ThemePack(
            name: "客船", loot: "消えた真珠", intro: "夜の航海中、客船の宝石室から真珠が消えた。",
            places: [.init(name: "甲板", object: "足あと", lead: "に残った", unit: "人分"), .init(name: "バー", object: "グラス"),
                     .init(name: "機関室", object: "軍手", unit: "組"), .init(name: "宝石室", object: "センサー記録", lead: "の", unit: "人分")],
            crimePlace: 3, slots: ["20時台", "21時台"],
            roles: ["船長", "バーテンダー", "機関士", "乗客", "船医"]),
        ThemePack(
            name: "オフィス", loot: "開けられた金庫", intro: "残業中のオフィスで、金庫が開けられていた。",
            places: [.init(name: "社長室", object: "入室記録", lead: "の", unit: "人分"), .init(name: "会議室", object: "資料", lead: "に開かれた", unit: "部"),
                     .init(name: "休憩室", object: "紙コップ"), .init(name: "駐車場", object: "車", lead: "に停まっていた", unit: "台")],
            crimePlace: 0, slots: ["19時台", "20時台"],
            roles: ["社長秘書", "経理", "営業", "警備員", "総務"]),
        ThemePack(
            name: "学校", loot: "破られた画集", intro: "放課後の学校で、貴重な画集のページが破られた。",
            places: [.init(name: "図書室", object: "入館記録", lead: "の", unit: "人分"), .init(name: "音楽室", object: "譜面台", unit: "台"),
                     .init(name: "体育館", object: "上履き", lead: "に残った", unit: "足"), .init(name: "屋上", object: "足あと", lead: "に残った", unit: "人分")],
            crimePlace: 0, slots: ["放課後", "夕方6時ごろ"],
            roles: ["図書委員", "吹奏楽部", "サッカー部", "美術部", "生徒会長"]),
    ]

    static let namePool = ["片桐", "大森", "柴田", "八木", "三宅", "森山", "西村", "小松", "榊原", "桜井", "宮田", "久保"]
}
