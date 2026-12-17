import SwiftUI
import SwiftData

/// 記録済みのデイリーの結果（記録の値だけで作る）
struct DailyRecordView: View {
    let dateKey: String
    @Environment(Router.self) private var router
    @Query private var dailyResults: [DailyResult]
    /// 再生成は 1 回だけ（body のたびに作らない）
    @State private var caseFile: CaseFile?

    private var record: DailyResult? { dailyResults.first { $0.dateKey == dateKey } }

    private var streak: Int {
        Streak.current(solvedKeys: Set(dailyResults.filter(\.solved).map(\.dateKey)),
                       recordedKeys: Set(dailyResults.map(\.dateKey)), today: dateKey)
    }

    var body: some View {
        ZStack {
            Color.paper.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 20) {
                    if let r = record {
                        banner(r)
                        answer(r)
                        stats(r)
                        buttons(r)
                    } else {
                        Text("記録がありません").foregroundStyle(Color.ink2)
                        Button("ホームへ") { router.path.removeAll() }.buttonStyle(PrimaryButtonStyle())
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 32)
            }
        }
        .task {
            if caseFile == nil {
                let key = dateKey
                caseFile = await Task.detached { DailyGenerator.cached(dateKey: key).caseFile }.value
            }
        }
    }

    private func banner(_ r: DailyResult) -> some View {
        VStack(spacing: 8) {
            Text("デイリー #\(r.number)").font(.system(.footnote, weight: .bold)).foregroundStyle(Color.ink2)
            Text(r.solved ? LocalizedStringKey("事件解決") : LocalizedStringKey("迷宮入り"))
                .scaledFont(40)
                .foregroundStyle(r.solved ? Color.shu : Color.ink)
            if r.solved { StarsView(count: r.stars, size: 28) }
        }
    }

    @ViewBuilder
    private func answer(_ r: DailyResult) -> some View {
        if let c = caseFile {
            let stored = [r.proofA, r.proofB].compactMap { $0 }.compactMap { c.item($0) }
            let pair: (Item, Item)? = stored.count == 2 ? (stored[0], stored[1]) : DailyGenerator.bestProof(c)
            AnswerCard(caseFile: c, pair: pair, explanation: explanation(c, pair))
        }
    }

    private func explanation(_ c: CaseFile, _ pair: (Item, Item)?) -> String {
        guard let (a, b) = pair else { return c.explanation }
        let (liar, other) = c.isCulpritStatement(a) ? (a, b) : (b, a)
        return CaseRenderer(language: AppLanguage.current).explanation(c, liar: liar, other: other)
    }

    private func stats(_ r: DailyResult) -> some View {
        HStack(spacing: 0) {
            stat("タイム", Scoring.timeString(r.seconds))
            stat("ミス", "\(r.mistakes)")
            stat("聞き込み", "\(r.asks)/\(CaseSession.maxAsks)")
        }
        .padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.sheet))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.rule, lineWidth: 1.5))
    }

    private func stat(_ title: LocalizedStringKey, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(title).font(.system(.caption, weight: .bold)).foregroundStyle(Color.ink2)
            Text(value).scaledFont(22, weight: .black, design: .rounded).monospacedDigit().foregroundStyle(Color.ink)
        }
        .frame(maxWidth: .infinity)
    }

    private func buttons(_ r: DailyResult) -> some View {
        VStack(spacing: 10) {
            ShareLink(item: ShareText.daily(number: r.number, solved: r.solved, seconds: r.seconds,
                                            asks: r.asks, stars: r.stars, streak: streak)) {
                Label("結果を共有", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(PrimaryButtonStyle())
            Button("練習でもう一度") {
                router.path.removeAll()
                router.path.append(.daily(dateKey))
            }
            .buttonStyle(PrimaryButtonStyle(filled: false))
            Button("ホームへ") { router.path.removeAll() }
                .buttonStyle(PrimaryButtonStyle(filled: false))
        }
    }
}
