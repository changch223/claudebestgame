import SwiftUI
import SwiftData
import StoreKit

struct ResultView: View {
    let session: CaseSession
    let route: Route
    let isPractice: Bool
    let onRetry: () -> Void
    let onHome: () -> Void
    let onNext: () -> Void

    @Query private var dailyResults: [DailyResult]
    @Query private var caseResults: [CaseResult]
    @Environment(Router.self) private var router
    @Environment(PurchaseStore.self) private var purchases
    @Environment(\.modelContext) private var ctx
    @Environment(\.requestReview) private var requestReview
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showAnswer = false
    @State private var appeared = false

    private var c: CaseFile { session.caseFile }
    private var solved: Bool { session.phase == .solved }
    private var isDaily: Bool { if case .daily = route { return true } else { return false } }
    private var isCustom: Bool { if case .custom = route { return true } else { return false } }
    private var revealAnswer: Bool { solved || isDaily || showAnswer }
    private var seconds: Int { session.seconds(at: .now) }

    /// 過去の事件には連続日数を出さない
    private var streak: Int {
        guard case .daily(let key) = route, key == DateKey.today() else { return 0 }
        return Streak.current(results: dailyResults, today: key)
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
            if reduceMotion {
                appeared = true
            } else {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) { appeared = true }
            }
        }
        .task { await askReviewIfNeeded() }
    }

    /// ミスなしで解いたとき、通算 3 件目以降、同じバージョンで 1 回だけ
    private func askReviewIfNeeded() async {
        guard !isPractice, !isCustom else { return }
        let defaults = UserDefaults.standard
        let version = ReviewPrompt.currentVersion
        guard ReviewPrompt.shouldAsk(solved: solved, mistakes: session.mistakes, totalSolved: ProgressStore.totalSolved(ctx),
                                     version: version, askedVersion: defaults.string(forKey: ReviewPrompt.versionKey)) else { return }
        try? await Task.sleep(for: .seconds(1.5))
        guard !Task.isCancelled else { return }
        defaults.set(version, forKey: ReviewPrompt.versionKey)
        requestReview()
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

    @ViewBuilder
    private var answerBlock: some View {
        if c.rule == .single {
            AnswerCard(caseFile: c, pair: session.decisivePair, explanation: explanation)
        } else {
            MultiAnswerCard(caseFile: c, proofs: session.liarProofs)
        }
    }

    private var explanation: String {
        // 本編は手書きの解説。デイリーと作った事件は実際に結んだ組（決め手）から作る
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
            switch route {
            case .daily(let key):
                dailyShare(key).buttonStyle(PrimaryButtonStyle())
                if !solved {
                    Button("もう一度挑む（練習）", action: onRetry).buttonStyle(PrimaryButtonStyle(filled: false))
                }
            case .chapter(let id):
                chapterButtons(id)
            case .custom(let payload):
                customButtons(payload)
            case .dailyRecord, .archive, .maker:
                EmptyView()
            }
            Button("ホームへ", action: onHome)
                .buttonStyle(PrimaryButtonStyle(filled: false))
        }
    }

    @ViewBuilder
    private func chapterButtons(_ id: String) -> some View {
        if solved {
            if let next = Library.shared.next(after: id) {
                let solvedIDs = Set(caseResults.filter(\.solved).map(\.caseID)).union([id])
                switch Library.shared.unlock(next.id, solved: solvedIDs, purchased: purchases.isPurchased) {
                case .open:
                    Button("次の事件へ", action: onNext).buttonStyle(PrimaryButtonStyle())
                case .needsPurchase:
                    Button("つづきを解放する") { router.showPurchase = true }.buttonStyle(PrimaryButtonStyle())
                case .needsPrevious:
                    EmptyView()
                }
            }
        } else {
            Button("もう一度挑む", action: onRetry).buttonStyle(PrimaryButtonStyle())
            showAnswerButton
        }
        if let found = Library.shared.locate(id) {
            ShareButton(
                text: {
                    ShareText.chapter(found.chapter.chapter, index: found.position + 1, solved: solved,
                                      seconds: seconds, asks: session.asksUsed, stars: session.stars)
                },
                card: {
                    ShareCardView(heading: Library.shared.title(of: found.chapter) + " " + c.title,
                                  tagline: ShareCardView.tagline(for: c.rule),
                                  result: resultLine,
                                  faces: ShareCardView.silhouettes(c))
                },
                label: { Label("結果を共有", systemImage: "square.and.arrow.up") })
                .buttonStyle(PrimaryButtonStyle(filled: false))
        }
    }

    @ViewBuilder
    private func customButtons(_ payload: String) -> some View {
        if !solved {
            Button("もう一度挑む", action: onRetry).buttonStyle(PrimaryButtonStyle())
            showAnswerButton
        }
        if let parts = Library.shared.parts, let custom = CustomCase(payload: payload, parts: parts) {
            ShareButton(
                text: { ShareText.custom(custom, title: c.title) },
                card: {
                    ShareCardView(heading: c.title, tagline: ShareCardView.tagline(for: c.rule),
                                  result: AppLanguage.tr("あなたは見抜ける？"), faces: ShareCardView.silhouettes(c))
                },
                label: { Label("この事件を送る", systemImage: "paperplane.fill") })
                .buttonStyle(PrimaryButtonStyle(filled: solved))
        }
    }

    @ViewBuilder
    private var showAnswerButton: some View {
        if !showAnswer {
            Button("答えを見る") {
                if reduceMotion { showAnswer = true } else { withAnimation(.spring) { showAnswer = true } }
            }
            .buttonStyle(PrimaryButtonStyle(filled: false))
        }
    }

    private var resultLine: String {
        solved ? AppLanguage.tr("%@で解決 %@", Scoring.timeString(seconds), String(repeating: "★", count: session.stars))
               : AppLanguage.tr("迷宮入り")
    }

    /// 共有は常に DailyResult の値から作る（練習の値は使わない）
    private func dailyShare(_ key: String) -> some View {
        let r = dailyResults.first { $0.dateKey == key }
        return DailyShareButton(number: r?.number ?? DateKey.number(key), solved: r?.solved ?? solved,
                                seconds: r?.seconds ?? seconds, asks: r?.asks ?? session.asksUsed,
                                stars: r?.stars ?? session.stars, streak: streak, caseFile: c) {
            Label("結果を共有", systemImage: "square.and.arrow.up")
        }
    }
}
