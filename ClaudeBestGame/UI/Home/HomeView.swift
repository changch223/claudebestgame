import SwiftUI
import SwiftData

struct HomeView: View {
    @Environment(Router.self) private var router
    @Environment(\.scenePhase) private var scenePhase
    @Query private var caseResults: [CaseResult]
    @Query private var dailyResults: [DailyResult]
    @State private var todayKey = DateKey.today()
    @State private var showSettings = false

    private static let lockedChapters: [(Int, LocalizedStringKey)] = [
        (2, "第2章 共犯"), (3, "第3章 白い嘘"), (4, "第4章 記憶違い"), (5, "第5章 黒幕"),
    ]

    private var cases: [CaseFile] { Library.shared.chapter1Cases }
    private var resultByID: [String: CaseResult] { Dictionary(caseResults.map { ($0.caseID, $0) }, uniquingKeysWith: { a, _ in a }) }
    private var solvedKeys: Set<String> { Set(dailyResults.filter(\.solved).map(\.dateKey)) }
    private var todayResult: DailyResult? { dailyResults.first { $0.dateKey == todayKey } }

    var body: some View {
        ZStack {
            Color.paper.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    title
                    dailyCard
                    casebook
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }
            .scrollIndicators(.hidden)
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showSettings = true } label: {
                    Image(systemName: "gearshape.fill").foregroundStyle(Color.ink2)
                }
                .accessibilityLabel("設定")
            }
        }
        .toolbarBackground(.hidden, for: .navigationBar)
        .task(id: todayKey) {
            // 今日の事件を先に作っておく（開始時に待たせない）
            let key = todayKey
            _ = await Task.detached(priority: .utility) { DailyGenerator.cached(dateKey: key) }.value
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            todayKey = DateKey.today()
        }
        .onChange(of: scenePhase) {
            if scenePhase == .active { todayKey = DateKey.today() }
        }
    }

    // MARK: 見出し

    private var title: some View {
        (Text("ウソつきは誰だ").foregroundStyle(Color.ink) + Text("？").foregroundStyle(Color.shu))
            .scaledFont(34)
            .minimumScaleFactor(0.7)
            .lineLimit(1)
            .padding(.top, 4)
            .accessibilityLabel("ウソつきは誰だ？")
    }

    // MARK: 今日の事件

    private var dailyCard: some View {
        let diff = DailyDifficulty.forDate(todayKey)
        let streak = Streak.current(solvedKeys: solvedKeys, recordedKeys: Set(dailyResults.map(\.dateKey)), today: todayKey)
        return VStack(alignment: .leading, spacing: 12) {
            Button {
                // 記録があれば結果画面、なければ事件を開始
                router.path.append(todayResult != nil ? .dailyRecord(todayKey) : .daily(todayKey))
            } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("今日の事件").font(.system(.footnote, weight: .black)).foregroundStyle(Color.shu)
                    Spacer()
                    if streak > 0 {
                        Text("🔥 \(streak)日連続")
                            .font(.system(.footnote, weight: .bold))
                            .foregroundStyle(Color.ink)
                    }
                }
                HStack(alignment: .firstTextBaseline) {
                    Text("#\(DateKey.number(todayKey))")
                        .scaledFont(34, weight: .black, design: .rounded)
                        .monospacedDigit()
                        .foregroundStyle(Color.ink)
                    Text(DateKey.display(todayKey)).font(.system(.subheadline)).foregroundStyle(Color.ink2)
                    Spacer()
                    HStack(spacing: 2) {
                        Text("難度").font(.system(.caption)).foregroundStyle(Color.ink2)
                        ForEach(0..<3, id: \.self) { i in
                            Image(systemName: i < diff.stars ? "star.fill" : "star")
                                .font(.system(.caption))
                                .foregroundStyle(i < diff.stars ? Color.shu : Color.rule)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("難度 \(diff.stars) / 3")
                }
                statusRow
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(PressableStyle())
            if let r = todayResult {
                ShareLink(item: ShareText.daily(number: r.number, solved: r.solved, seconds: r.seconds,
                                                asks: r.asks, stars: r.stars, streak: streak)) {
                    Label("結果を共有", systemImage: "square.and.arrow.up")
                        .font(.system(.subheadline, weight: .bold))
                        .foregroundStyle(Color.shu)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.sheet))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.shu, lineWidth: 2))
    }

    private var statusRow: some View {
        Group {
            if let r = todayResult {
                if r.solved {
                    HStack(spacing: 8) {
                        StarsView(count: r.stars, size: 15)
                        Text("解決 \(Scoring.timeString(r.seconds))")
                            .font(.system(.subheadline, weight: .bold)).monospacedDigit().foregroundStyle(Color.ink)
                    }
                } else {
                    Text("迷宮入り").font(.system(.subheadline, weight: .bold)).foregroundStyle(Color.ink2)
                }
            } else {
                HStack {
                    Text("未挑戦").font(.system(.subheadline, weight: .bold)).foregroundStyle(Color.ink)
                    Spacer()
                    Text("挑む")
                        .font(.system(.subheadline, weight: .bold))
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 16).padding(.vertical, 6)
                        .background(Capsule().fill(Color.shu))
                }
            }
        }
    }

    // MARK: 事件簿

    private var casebook: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("事件簿").scaledFont(20).foregroundStyle(Color.ink)
            chapter1
            ForEach(Self.lockedChapters, id: \.0) { _, title in
                HStack {
                    Image(systemName: "lock.fill").foregroundStyle(Color.ink2).accessibilityHidden(true)
                    Text(title).font(.system(.body, weight: .bold)).foregroundStyle(Color.ink2)
                    Spacer()
                    Text("近日公開").font(.system(.caption, weight: .bold)).foregroundStyle(Color.ink2)
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.sheet.opacity(0.6)))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.rule, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var chapter1: some View {
        let results = resultByID
        let nextIndex = cases.firstIndex { results[$0.id]?.solved != true }
        return VStack(alignment: .leading, spacing: 8) {
            Text("第1章 ひとりの嘘").font(.system(.body, weight: .black)).foregroundStyle(Color.ink)
            ForEach(Array(cases.enumerated()), id: \.element.id) { i, c in
                let r = results[c.id]
                let solved = r?.solved == true
                let unlocked = i == 0 || results[cases[i - 1].id]?.solved == true || DebugFlags.unlockAll
                let isNext = i == nextIndex
                Button {
                    router.path.append(.chapter(c.id))
                } label: {
                    HStack(spacing: 12) {
                        Text("\(i + 1)")
                            .scaledFont(15, weight: .black, design: .rounded)
                            .foregroundStyle(unlocked ? Color.sheet : Color.ink2)
                            .frame(width: 30, height: 30)
                            .background(Circle().fill(unlocked ? (isNext ? Color.shu : Color.ink) : Color.rule))
                        Text(c.title)
                            .font(.system(.body, weight: isNext ? .black : .bold))
                            .foregroundStyle(unlocked ? Color.ink : Color.ink2)
                            .lineLimit(1)
                        Spacer()
                        if !unlocked {
                            Image(systemName: "lock.fill").foregroundStyle(Color.ink2).accessibilityHidden(true)
                        } else if solved, let r {
                            VStack(alignment: .trailing, spacing: 2) {
                                StarsView(count: r.bestStars, size: 12)
                                Text(Scoring.timeString(r.bestSeconds))
                                    .font(.system(.caption2)).monospacedDigit().foregroundStyle(Color.ink2)
                            }
                        } else if isNext {
                            Image(systemName: "chevron.right.circle.fill").foregroundStyle(Color.shu).font(.system(size: 20)).accessibilityHidden(true)
                        }
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.sheet))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(isNext ? Color.shu : Color.rule, lineWidth: isNext ? 2 : 1.5))
                }
                .buttonStyle(PressableStyle())
                .disabled(!unlocked)
            }
        }
    }
}
