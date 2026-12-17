import SwiftUI
import SwiftData

struct ResultView: View {
    let session: CaseSession
    let route: Route
    let isPractice: Bool
    let onRetry: () -> Void
    let onHome: () -> Void
    let onNext: () -> Void

    @Query private var dailyResults: [DailyResult]
    @State private var showAnswer = false
    @State private var appeared = false

    private var c: CaseFile { session.caseFile }
    private var solved: Bool { session.phase == .solved }
    private var isDaily: Bool { if case .daily = route { return true } else { return false } }
    private var revealAnswer: Bool { solved || isDaily || showAnswer }
    private var seconds: Int { session.seconds(at: .now) }

    private var streak: Int {
        guard case .daily(let key) = route else { return 0 }
        return Streak.current(solvedKeys: Set(dailyResults.filter(\.solved).map(\.dateKey)),
                              recordedKeys: Set(dailyResults.map(\.dateKey)), today: key)
    }

    private var nextCase: CaseFile? {
        guard case .chapter(let id) = route else { return nil }
        let cases = Library.shared.chapter1Cases
        guard let i = cases.firstIndex(where: { $0.id == id }), i + 1 < cases.count else { return nil }
        return cases[i + 1]
    }

    var body: some View {
        ZStack {
            Color.paper.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 20) {
                    banner
                    if revealAnswer { answerBlock }
                    stats
                    if isPractice {
                        Text("練習です。記録には残りません")
                            .font(.system(.caption))
                            .foregroundStyle(Color.ink2)
                    }
                    buttons
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 32)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) { appeared = true }
        }
    }

    // MARK: 見出し

    private var banner: some View {
        VStack(spacing: 8) {
            Text(solved ? LocalizedStringKey("事件解決") : LocalizedStringKey("迷宮入り"))
                .scaledFont(40)
                .foregroundStyle(solved ? Color.shu : Color.ink)
                .scaleEffect(appeared ? 1 : 1.6)
                .opacity(appeared ? 1 : 0)
            if solved {
                StarsView(count: session.stars, size: 28)
                    .scaleEffect(appeared ? 1 : 0.4)
            } else {
                Text("信用を失い、犯人は逃げ切った")
                    .font(.system(.subheadline))
                    .foregroundStyle(Color.ink2)
            }
        }
        .padding(.top, 8)
    }

    // MARK: 答え

    private var answerBlock: some View {
        AnswerCard(caseFile: c, pair: session.decisivePair, explanation: explanation)
    }

    private var explanation: String {
        // 第1章は手書きの解説。デイリーは実際に結んだ組（決め手）から作る
        if !isDaily, !c.explanation.isEmpty { return c.explanation }
        if let (a, b) = session.decisivePair {
            let (liar, other) = c.isCulpritStatement(a) ? (a, b) : (b, a)
            return CaseRenderer(language: AppLanguage.current).explanation(c, liar: liar, other: other)
        }
        return c.explanation
    }

    // MARK: 数字

    private var stats: some View {
        HStack(spacing: 0) {
            stat("タイム", Scoring.timeString(seconds))
            stat("ミス", "\(session.mistakes)")
            stat("聞き込み", "\(session.asksUsed)/\(CaseSession.maxAsks)")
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

    // MARK: ボタン

    private var buttons: some View {
        VStack(spacing: 10) {
            if isDaily {
                ShareLink(item: shareText) {
                    Label("結果を共有", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(PrimaryButtonStyle())
                if !solved {
                    Button("もう一度挑む（練習）", action: onRetry).buttonStyle(PrimaryButtonStyle(filled: false))
                }
            } else if solved {
                if nextCase != nil {
                    Button("次の事件へ", action: onNext).buttonStyle(PrimaryButtonStyle())
                }
            } else {
                Button("もう一度挑む", action: onRetry).buttonStyle(PrimaryButtonStyle())
                if !showAnswer {
                    Button("答えを見る") { withAnimation(.spring) { showAnswer = true } }
                        .buttonStyle(PrimaryButtonStyle(filled: false))
                }
            }
            Button("ホームへ", action: onHome)
                .buttonStyle(PrimaryButtonStyle(filled: isDaily ? false : (solved && nextCase == nil)))
        }
    }

    /// 共有テキストは常に DailyResult の値から作る（練習の値は使わない）
    private var shareText: String {
        let key = dateKeyValue
        if let r = dailyResults.first(where: { $0.dateKey == key }) {
            return ShareText.daily(number: r.number, solved: r.solved, seconds: r.seconds,
                                   asks: r.asks, stars: r.stars, streak: streak)
        }
        return ShareText.daily(number: DateKey.number(key), solved: solved, seconds: seconds,
                               asks: session.asksUsed, stars: session.stars, streak: streak)
    }

    private var dateKeyValue: String {
        if case .daily(let k) = route { return k }
        return DateKey.epoch
    }
}
