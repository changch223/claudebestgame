import SwiftUI
import WidgetKit

/// 事前計算した 1 日分（tools/widget-data で書き出す）
nonisolated struct WidgetRow: Decodable, Sendable {
    var f: [[Int]]
    var who: Int
    var ja: String
    var en: String
    var tja: String
    var ten: String

    var faces: [FaceSpec] {
        f.filter { $0.count == 4 }.map { FaceSpec(hair: $0[0], accessory: $0[1], skin: $0[2], top: $0[3]) }
    }

    static func load(number: Int) -> WidgetRow? {
        guard let url = Bundle.main.url(forResource: "widget-daily", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let all = try? JSONDecoder().decode([WidgetRow].self, from: data),
              all.indices.contains(number - 1) else { return nil }
        return all[number - 1]
    }
}

nonisolated struct CaseEntry: TimelineEntry, Sendable {
    var date: Date
    var number: Int
    var row: WidgetRow?
}

nonisolated struct CaseProvider: TimelineProvider {
    private func entry(_ date: Date) -> CaseEntry {
        let n = DateKey.number(DateKey.key(for: date))
        return CaseEntry(date: date, number: n, row: WidgetRow.load(number: n))
    }
    func placeholder(in context: Context) -> CaseEntry { entry(.now) }
    func getSnapshot(in context: Context, completion: @escaping @Sendable (CaseEntry) -> Void) { completion(entry(.now)) }
    /// 今日と、これから 3 日分の午前 0 時
    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<CaseEntry>) -> Void) {
        let cal = Calendar.current, start = cal.startOfDay(for: .now)
        let days = (1...3).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
        completion(Timeline(entries: [entry(.now)] + days.map(entry), policy: .atEnd))
    }
}

struct CaseWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CaseEntry
    private var isJa: Bool { (Locale.preferredLanguages.first ?? "en").hasPrefix("ja") }
    private var label: String { isJa ? "今日の事件 #\(entry.number)" : "Today's Case #\(entry.number)" }
    private var ask: String { isJa ? "嘘つきは誰だ？" : "Who's lying?" }
    private var line: String {
        guard let r = entry.row else { return ask }
        return isJa ? "「\(r.ja)」" : "\u{201C}\(r.en)\u{201D}"
    }

    var body: some View {
        switch family {
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text(label).font(.headline).widgetAccentable()
                Text(line).font(.caption).lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .containerBackground(for: .widget) { Color.clear }
        case .systemMedium:
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(label).font(.system(size: 14, weight: .black))
                    Spacer()
                    Text(ask).font(.system(size: 13, weight: .bold)).opacity(0.85)
                }
                Text(line).font(.system(size: 14, weight: .semibold)).lineLimit(2).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                HStack(alignment: .bottom, spacing: 0) {
                    let faces = entry.row?.faces ?? []
                    ForEach(faces.indices, id: \.self) { i in
                        FaceView(spec: faces[i], mood: i == entry.row?.who ? .selected : .calm)
                            .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 74)
                .padding(.bottom, -16)
            }
            .foregroundStyle(.white)
            .containerBackground(for: .widget) { background }
        default:
            VStack(alignment: .leading, spacing: 4) {
                Text(label).font(.system(size: 13, weight: .black)).lineLimit(1).minimumScaleFactor(0.7)
                Text(line).font(.system(size: 12, weight: .semibold)).lineLimit(3).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                if let r = entry.row, r.faces.indices.contains(r.who) {
                    FaceView(spec: r.faces[r.who], mood: .selected)
                        .frame(height: 70).frame(maxWidth: .infinity)
                        .padding(.bottom, -16)
                }
            }
            .foregroundStyle(.white)
            .containerBackground(for: .widget) { background }
        }
    }

    private var background: Color { .night }
}

struct CaseWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TodayCase", provider: CaseProvider()) { entry in
            CaseWidgetView(entry: entry).widgetURL(URL(string: "wholies://today"))
        }
        .configurationDisplayName(Text(isJa ? "今日の事件" : "Today's Case"))
        .description(Text(isJa ? "今日の容疑者と、証言をひとつ表示します。" : "Shows today's suspects and one of their statements."))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
    private var isJa: Bool { (Locale.preferredLanguages.first ?? "en").hasPrefix("ja") }
}

@main
struct WhoIsLyingWidgets: WidgetBundle {
    var body: some Widget { CaseWidget() }
}
