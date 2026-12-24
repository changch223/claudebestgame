import SwiftUI
import SwiftData

/// 過去の事件（#1 から昨日まで）を月ごとのカレンダーで
struct ArchiveView: View {
    @Environment(Router.self) private var router
    @Query private var dailyResults: [DailyResult]
    @State private var todayKey = DateKey.today()

    enum State_: Equatable { case solved, failed, unplayed }

    struct Month: Identifiable, Equatable {
        var year: Int
        var month: Int
        /// その月の 1 日の曜日（0 = 月 ... 6 = 日）の前の空き。日曜始まり
        var lead: Int
        /// 事件のある日（#1 以降、昨日まで）だけキーを持つ
        var days: [String?]
        var id: Int { year * 12 + month }
    }

    /// 新しい月が上
    static func months(today: String) -> [Month] {
        let first = DateKey.days(DateKey.epoch), last = DateKey.days(today) - 1
        guard last >= first else { return [] }
        var out: [Month] = []
        var cursor = DateKey.epoch
        while DateKey.days(cursor) <= last, let (y, m, _) = DateKey.parse(cursor) {
            let start = DateKey.days(String(format: "%04d-%02d-01", y, m))
            let next = DateKey.days(String(format: "%04d-%02d-01", m == 12 ? y + 1 : y, m == 12 ? 1 : m + 1))
            let days: [String?] = (start..<next).map { $0 >= first && $0 <= last ? DateKey.key(fromDays: $0) : nil }
            let lead = (DateKey.weekday(DateKey.key(fromDays: start)) + 1) % 7
            out.append(Month(year: y, month: m, lead: lead, days: days))
            cursor = DateKey.key(fromDays: next)
        }
        return out.reversed()
    }

    var body: some View {
        let records = Dictionary(dailyResults.map { ($0.dateKey, $0.solved) }, uniquingKeysWith: { a, _ in a })
        let months = Self.months(today: todayKey)
        ZStack {
            Color.paper.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    legend
                    if months.isEmpty {
                        Text("過去の事件はまだありません").foregroundStyle(Color.ink2)
                    }
                    ForEach(months) { month($0, records: records) }
                }
                .padding(16)
            }
        }
        .navigationTitle("過去の事件")
        .navigationBarTitleDisplayMode(.inline)
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            todayKey = DateKey.today()
        }
    }

    private var legend: some View {
        HStack(spacing: 14) {
            legendItem(.solved, "解決")
            legendItem(.failed, "迷宮入り")
            legendItem(.unplayed, "未挑戦")
        }
        .font(.system(.caption, weight: .bold))
        .foregroundStyle(Color.ink2)
    }

    private func legendItem(_ state: State_, _ label: LocalizedStringKey) -> some View {
        HStack(spacing: 6) {
            mark(state).frame(width: 18, height: 18)
            Text(label)
        }
    }

    private func mark(_ state: State_) -> some View {
        ZStack {
            switch state {
            case .solved:
                RoundedRectangle(cornerRadius: 6).fill(Color.shu)
                Image(systemName: "checkmark").font(.system(size: 9, weight: .black)).foregroundStyle(Color.sheet)
            case .failed:
                RoundedRectangle(cornerRadius: 6).fill(Color.rule)
                Image(systemName: "xmark").font(.system(size: 9, weight: .black)).foregroundStyle(Color.ink)
            case .unplayed:
                RoundedRectangle(cornerRadius: 6).fill(Color.sheet)
                RoundedRectangle(cornerRadius: 6).strokeBorder(Color.rule, lineWidth: 1.5)
            }
        }
        .accessibilityHidden(true)
    }

    private func month(_ m: Month, records: [String: Bool]) -> some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)
        let cells: [(Int, String?, Int)] = (0..<m.lead).map { (-$0 - 1, nil, 0) }
            + m.days.enumerated().map { ($0.offset, $0.element, $0.offset + 1) }
        return VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: Self.title(m))
                .scaledFont(18)
                .foregroundStyle(Color.ink)
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(cells, id: \.0) { _, key, day in
                    if let key {
                        cell(key: key, day: day, solved: records[key])
                    } else {
                        Text(verbatim: day == 0 ? "" : "\(day)")
                            .font(.system(.footnote))
                            .foregroundStyle(Color.ink2.opacity(0.4))
                            .frame(height: 46)
                            .accessibilityHidden(true)
                    }
                }
            }
            // 7 列に収まる大きさまで（読み上げのラベルは別に付けている）
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
    }

    private func cell(key: String, day: Int, solved: Bool?) -> some View {
        let state: State_ = solved == nil ? .unplayed : (solved == true ? .solved : .failed)
        return Button {
            router.path.append(solved == nil ? .daily(key) : .dailyRecord(key))
        } label: {
            VStack(spacing: 2) {
                Text(verbatim: "\(day)").font(.system(.footnote, weight: .black)).lineLimit(1).minimumScaleFactor(0.6)
                Image(systemName: state == .solved ? "checkmark" : (state == .failed ? "xmark" : "circle.dotted"))
                    .font(.system(size: 10, weight: .black))
            }
            .foregroundStyle(state == .solved ? Color.sheet : Color.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(state == .solved ? Color.shu : (state == .failed ? Color.rule : Color.sheet)))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(state == .solved ? Color.shu : Color.rule, lineWidth: 1.5))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(AppLanguage.tr("%@ #%lld %@", DateKey.display(key), DateKey.number(key),
                                           AppLanguage.tr(state == .solved ? "解決" : (state == .failed ? "迷宮入り" : "未挑戦"))))
    }

    static func title(_ m: Month, language: CaseLanguage = AppLanguage.current) -> String {
        let date = Date(timeIntervalSince1970: Double(DateKey.days(String(format: "%04d-%02d-15", m.year, m.month))) * 86_400)
        let f = DateFormatter()
        f.locale = Locale(identifier: language.rawValue)
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = TimeZone(identifier: "UTC")
        f.setLocalizedDateFormatFromTemplate("yMMMM")
        return f.string(from: date)
    }
}
