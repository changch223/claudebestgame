import SwiftUI
import SwiftData

struct HomeView: View {
    @Environment(Router.self) private var router
    @Environment(PurchaseStore.self) private var purchases
    @Environment(\.scenePhase) private var scenePhase
    @Query private var caseResults: [CaseResult]
    @Query private var dailyResults: [DailyResult]
    @State private var todayKey = DateKey.today()
    @State private var todayCase: CaseFile?
    /// 開いている章。nil なら、まだ解いていない最初の章
    @State private var openChapters: Set<Int>?

    private var chapters: [Chapter] { Library.shared.chapters }
    private var resultByID: [String: CaseResult] { Dictionary(caseResults.map { ($0.caseID, $0) }, uniquingKeysWith: { a, _ in a }) }
    private var solvedIDs: Set<String> { Set(caseResults.filter(\.solved).map(\.caseID)) }
    private var todayResult: DailyResult? { dailyResults.first { $0.dateKey == todayKey } }

    var body: some View {
        @Bindable var router = router
        ZStack {
            Color.paper.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    title
                    dailyCard
                    extras
                    casebook
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }
            .scrollIndicators(.hidden)
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { router.showSettings = true } label: {
                    Image(systemName: "gearshape.fill").foregroundStyle(Color.ink2)
                }
                .accessibilityLabel("設定")
            }
        }
        .toolbarBackground(.hidden, for: .navigationBar)
        .task(id: todayKey) {
            // 今日の事件を先に作っておく（開始時に待たせない）
            let key = todayKey
            todayCase = await Task.detached(priority: .utility) { DailyGenerator.cached(dateKey: key).caseFile }.value
        }
        .sheet(isPresented: $router.showSettings) { SettingsView() }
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
        let streak = Streak.current(results: dailyResults, today: todayKey)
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
                if let c = todayCase, todayResult == nil {
                    faces(c)
                }
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline) {
                        dailyNumber
                        dailyDate
                        Spacer()
                        difficulty(diff.stars)
                    }
                    // 大きな文字では縦に積む（番号を途中で折り返さない）
                    VStack(alignment: .leading, spacing: 2) {
                        dailyNumber
                        dailyDate
                        difficulty(diff.stars)
                    }
                }
                statusRow
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(PressableStyle())
            if let r = todayResult {
                DailyShareButton(number: r.number, solved: r.solved, seconds: r.seconds,
                                 asks: r.asks, stars: r.stars, streak: streak, caseFile: todayCase) {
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

    private func faces(_ c: CaseFile) -> some View {
        let specs = c.faces
        return HStack(spacing: 0) {
            ForEach(specs.indices, id: \.self) { i in
                FaceView(spec: specs[i])
                    .frame(maxWidth: .infinity)
                    .frame(height: 96)
            }
        }
        .padding(.top, 6)
        .background(Color.night)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var dailyNumber: some View {
        Text("#\(DateKey.number(todayKey))")
            .scaledFont(34, weight: .black, design: .rounded)
            .monospacedDigit()
            .foregroundStyle(Color.ink)
            .fixedSize()
    }

    private var dailyDate: some View {
        Text(DateKey.display(todayKey)).font(.system(.subheadline)).foregroundStyle(Color.ink2).fixedSize()
    }

    private func difficulty(_ stars: Int) -> some View {
        HStack(spacing: 2) {
            Text("難度").font(.system(.caption)).foregroundStyle(Color.ink2)
            ForEach(0..<3, id: \.self) { i in
                Image(systemName: i < stars ? "star.fill" : "star")
                    .font(.system(.caption))
                    .foregroundStyle(i < stars ? Color.shu : Color.rule)
            }
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("難度 \(stars) / 3")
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

    // MARK: 過去の事件・事件を作る

    private var extras: some View {
        VStack(spacing: 8) {
            extra("過去の事件", symbol: "calendar", route: .archive)
            extra("事件を作って送る", symbol: "paperplane.fill", route: .maker)
        }
    }

    private func extra(_ title: LocalizedStringKey, symbol: String, route: Route) -> some View {
        Button {
            router.path.append(route)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: symbol).foregroundStyle(Color.shu).frame(width: 24).accessibilityHidden(true)
                Text(title).font(.system(.body, weight: .bold)).foregroundStyle(Color.ink)
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(Color.ink2).accessibilityHidden(true)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.sheet))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.rule, lineWidth: 1.5))
        }
        .buttonStyle(PressableStyle())
    }

    // MARK: 事件簿

    private var casebook: some View {
        let solved = solvedIDs
        let current = chapters.first { ch in ch.cases.contains { !solved.contains($0.id) } }?.chapter
        let open = openChapters ?? Set([current ?? 1])
        return VStack(alignment: .leading, spacing: 14) {
            Text("事件簿").scaledFont(20).foregroundStyle(Color.ink)
            ForEach(chapters, id: \.chapter) { ch in
                let expanded = open.contains(ch.chapter)
                Button {
                    openChapters = expanded ? open.subtracting([ch.chapter]) : open.union([ch.chapter])
                } label: {
                    HStack {
                        Text(verbatim: Library.shared.title(of: ch))
                            .font(.system(.body, weight: .black))
                            .foregroundStyle(Color.ink)
                            .multilineTextAlignment(.leading)
                        Spacer()
                        Text(verbatim: "\(ch.cases.filter { solved.contains($0.id) }.count)/\(ch.cases.count)")
                            .font(.system(.footnote, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(Color.ink2)
                        Image(systemName: expanded ? "chevron.up" : "chevron.down")
                            .foregroundStyle(Color.ink2)
                            .accessibilityHidden(true)
                    }
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
                .accessibilityAddTraits(.isHeader)
                if expanded { rows(ch, solved: solved) }
            }
        }
    }

    private func rows(_ chapter: Chapter, solved: Set<String>) -> some View {
        let results = resultByID
        let cases = chapter.cases
        let nextIndex = cases.firstIndex { !solved.contains($0.id) }
        return VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(cases.enumerated()), id: \.element.id) { i, c in
                let lock = Library.shared.unlock(c.id, solved: solved, purchased: purchases.isPurchased)
                let unlocked = lock == .open
                let isNext = i == nextIndex && unlocked
                Button {
                    if lock == .needsPurchase {
                        router.showPurchase = true
                    } else {
                        router.path.append(.chapter(c.id))
                    }
                } label: {
                    row(number: i + 1, caseFile: c, result: results[c.id], lock: lock, isNext: isNext)
                }
                .buttonStyle(PressableStyle())
                .disabled(lock == .needsPrevious)
            }
        }
    }

    private func row(number: Int, caseFile c: CaseFile, result r: CaseResult?, lock: Unlock, isNext: Bool) -> some View {
        let unlocked = lock == .open
        return HStack(spacing: 12) {
            Text("\(number)")
                .scaledFont(15, weight: .black, design: .rounded)
                .foregroundStyle(unlocked ? Color.sheet : Color.ink2)
                .frame(width: 30, height: 30)
                .background(Circle().fill(unlocked ? (isNext ? Color.shu : Color.ink) : Color.rule))
            Text(c.title)
                .font(.system(.body, weight: isNext ? .black : .bold))
                .foregroundStyle(unlocked ? Color.ink : Color.ink2)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer()
            if lock == .needsPurchase {
                Label("解放", systemImage: "lock.fill")
                    .font(.system(.caption, weight: .bold))
                    .foregroundStyle(Color.shu)
            } else if !unlocked {
                Image(systemName: "lock.fill").foregroundStyle(Color.ink2).accessibilityHidden(true)
            } else if let r, r.solved {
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
}
