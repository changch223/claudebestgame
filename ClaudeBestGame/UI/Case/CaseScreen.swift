import SwiftUI
import SwiftData
import os

/// 経路から事件を解決し、セッションを作って CaseView に渡す
struct CaseScreen: View {
    let route: Route
    @Environment(\.modelContext) private var ctx
    @Environment(Router.self) private var router
    @State private var session: CaseSession?
    @State private var attempt = 0

    private static let logger = Logger(subsystem: "CHIA.ClaudeBestGame", category: "CaseScreen")

    var body: some View {
        ZStack {
            Color.paper.ignoresSafeArea()
            if let session {
                CaseView(session: session, route: route, onRetry: retry)
                    .id(attempt)
            } else {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("事件を準備中…")
                        .font(.system(.subheadline))
                        .foregroundStyle(Color.ink2)
                }
            }
        }
        .overlay(alignment: .topLeading) {
            // 読み込み中でも戻れる（記録はしない・確認も不要）
            if session == nil {
                BackButton { router.path.removeAll() }
                    .padding(.leading, 16)
                    .padding(.top, 10)
            }
        }
        .task {
            if session == nil { session = await makeSession() }
        }
    }

    /// デイリーの生成と最小の聞き込み数の計算は重いことがあるので、メインスレッド外で行う
    private func makeSession() async -> CaseSession? {
        let source: @Sendable () -> CaseFile?
        switch route {
        case .chapter(let id):
            let file = Library.shared.locate(id).map { $0.chapter.cases[$0.position] } ?? Library.shared.allCases.first
            source = { file }
        case .daily(let key), .dailyRecord(let key):
            source = { DailyGenerator.cached(dateKey: key).caseFile }
        case .custom(let payload):
            let parts = Library.shared.parts
            let language = AppLanguage.current
            source = {
                parts.flatMap { p in CustomCase(payload: payload, parts: p)?.caseFile(parts: p, language: language) }
            }
        case .archive, .maker:
            return nil
        }
        let logger = Self.logger
        let made = await Task.detached(priority: .userInitiated) { () -> (CaseFile, Int)? in
            guard let file = source() else { return nil }
            let start = Date()
            let minAsks = CaseSession.computeMinAsks(file)
            logger.debug("minAsks \(file.id): \(Date().timeIntervalSince(start) * 1000) ms")
            return (file, minAsks)
        }.value
        guard let (file, minAsks) = made else {
            router.path.removeAll()
            router.brokenLink = true
            return nil
        }
        return CaseSession(caseFile: file, isPractice: practice(), minAsks: minAsks)
    }

    private func retry() {
        guard let old = session else { return }
        attempt += 1
        session = CaseSession(caseFile: old.caseFile, isPractice: practice(), minAsks: old.minAsks)
    }

    /// デイリーは、その日の記録がすでにあれば練習（保存しない）
    private func practice() -> Bool {
        guard case .daily(let key) = route else { return false }
        return ProgressStore.dailyResult(ctx, dateKey: key) != nil
    }
}

struct BackButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.left")
                .font(.system(.body, weight: .bold))
                .foregroundStyle(Color.ink)
                .frame(width: 36, height: 36)
                .background(Circle().fill(Color.sheet))
                .overlay(Circle().strokeBorder(Color.rule, lineWidth: 1))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("ホームへ戻る")
    }
}

extension CaseRule {
    /// 事件画面に常に出す、規則の一文
    var sentence: String {
        switch self {
        case .single: return AppLanguage.tr("犯人だけが嘘をつく")
        case .accomplices: return AppLanguage.tr("嘘つきは2人。ふたりとも犯人")
        case .whiteLie: return AppLanguage.tr("犯人と、犯人をかばう人が嘘をつく。犯人は、犯行の時間に現場にいた、ただ1人")
        case .mistake: return AppLanguage.tr("犯人のほかに、勘違いしている人が1人いる。その人も、自分がいた場所は必ず正しく話す")
        }
    }
}

/// 進行中の「今日の事件」からリンクで離れるときも、戻るボタンと同じ確認を出す
private struct LeaveForLink: ViewModifier {
    let route: Route
    let mustConfirm: Bool
    /// 「どちらが嘘？」の表示中は、答え終わってから聞く
    let choosing: Bool
    @Binding var confirming: Bool
    @Environment(Router.self) private var router

    func body(content: Content) -> some View {
        content
            .onChange(of: mustConfirm, initial: true) { _, must in
                router.confirmRoute = must ? route : nil
                if !must, !router.leaveConfirmed { router.pendingLink = nil }
            }
            .onChange(of: router.pendingLink) { ask() }
            .onChange(of: choosing) { ask() }
    }

    private func ask() {
        if router.pendingLink != nil, mustConfirm, !choosing { confirming = true }
    }
}

struct CaseView: View {
    let session: CaseSession
    let route: Route
    let onRetry: () -> Void

    @Environment(Router.self) private var router
    @Environment(\.modelContext) private var ctx
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(SettingsKey.haptics) private var haptics = true
    @State private var frames: [String: CGRect] = [:]
    @State private var confirmingLeave = false

    var body: some View {
        @Bindable var session = session
        ZStack {
            VStack(spacing: 0) {
                header
                GeometryReader { g in
                    ScrollView {
                        content(height: g.size.height)
                    }
                    .scrollDisabled(session.dragSourceID != nil)
                    .scrollIndicators(.hidden)
                }
            }
            .overlay(alignment: .bottom) { toast }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if session.askingCulprit && session.isPlaying {
                    CulpritPanel(session: session)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom))
                }
            }

            if session.showResult {
                ResultView(session: session, route: route, isPractice: session.isPractice,
                           onRetry: onRetry, onHome: { router.path.removeAll() }, onNext: goNext)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
                    .zIndex(1)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: session.showResult)
        .animation(.easeInOut(duration: 0.25), value: session.askingCulprit)
        .sheet(item: $session.pendingChoice) { choice in
            WhoLiesSheet(session: session, choice: choice)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .interactiveDismissDisabled()
        }
        .confirmationDialog(isPast ? Text("やめるとこの事件は迷宮入りとして記録されます") : Text("やめると今日の事件は迷宮入りとして記録されます"),
                            isPresented: $confirmingLeave, titleVisibility: .visible) {
            Button("やめて迷宮入りにする", role: .destructive) {
                session.forfeit()
                record()
                if router.pendingLink == nil { leave() } else { router.leaveConfirmed = true }
            }
            Button("続ける", role: .cancel) { router.pendingLink = nil }
        }
        .onChange(of: session.phase) { record() }
        .modifier(LeaveForLink(route: route, mustConfirm: mustConfirmLeave, choosing: session.pendingChoice != nil, confirming: $confirmingLeave))
        // 触覚
        .sensoryFeedback(.selection, trigger: session.selectedID) { _, new in haptics && new != nil }
        .sensoryFeedback(.impact(weight: .medium), trigger: session.dragSourceID) { _, new in haptics && new != nil }
        .sensoryFeedback(.selection, trigger: session.dragTargetID) { _, new in haptics && new != nil }
        .sensoryFeedback(.error, trigger: session.missToken) { _, _ in haptics }
        .sensoryFeedback(.success, trigger: session.solveToken) { _, _ in haptics }
        .sensoryFeedback(.impact(flexibility: .soft), trigger: session.askToken) { _, _ in haptics }
        // 効果音
        .onChange(of: session.selectedID) { _, new in if new != nil { SoundPlayer.shared.play(.select) } }
        .onChange(of: session.dragSourceID) { _, new in if new != nil { SoundPlayer.shared.play(.select) } }
        .onChange(of: session.missToken) { SoundPlayer.shared.play(.miss) }
        .onChange(of: session.solveToken) { SoundPlayer.shared.play(session.phase == .solved ? .solve : .stamp) }
        #if DEBUG
        .task {
            guard let mode = DebugFlags.play else { return }
            try? await Task.sleep(for: .seconds(1))
            await session.debugPlay(mode)
        }
        #endif
    }

    private var isDaily: Bool { if case .daily = route { return true } else { return false } }
    private var isPast: Bool { if case .daily(let key) = route { return key < DateKey.today() } else { return false } }

    private var mustConfirmLeave: Bool { isDaily && !session.isPractice && session.isPlaying }

    private func leave() {
        if !router.path.isEmpty { router.path.removeLast() }
    }

    // MARK: ヘッダー

    private var trustMeter: some View {
        HStack(spacing: 6) {
            Text("信用").font(.system(.caption, weight: .bold)).foregroundStyle(Color.ink2)
            ForEach(0..<CaseSession.maxTrust, id: \.self) { i in
                Image(systemName: i < session.trust ? "circle.fill" : "circle")
                    .font(.system(.subheadline))
                    .foregroundStyle(i < session.trust ? Color.shu : Color.ink2)
                    .scaleEffect(i < session.trust ? 1 : 0.8)
            }
        }
        .fixedSize()
        .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.5), value: session.trust)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("信用 残り \(session.trust)")
    }

    private var asksMeter: some View {
        HStack(spacing: 4) {
            Text("聞き込み").font(.system(.caption, weight: .bold)).foregroundStyle(Color.ink2)
            ForEach(0..<CaseSession.maxAsks, id: \.self) { i in
                Image(systemName: "magnifyingglass")
                    .font(.system(.subheadline, weight: .bold))
                    .foregroundStyle(i < session.asksLeft ? Color.ink : Color.rule)
            }
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("聞き込み 残り \(session.asksLeft)")
    }

    private var header: some View {
        VStack(spacing: 6) {
            HStack(spacing: 12) {
                BackButton {
                    if mustConfirmLeave {
                        confirmingLeave = true
                    } else {
                        leave()
                    }
                }

                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: caseLabel)
                        .font(.system(.caption, weight: .bold))
                        .foregroundStyle(Color.ink2)
                        .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                        .minimumScaleFactor(0.7)
                    Text(session.caseFile.title)
                        .scaledFont(19)
                        .foregroundStyle(Color.ink)
                        .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                        .minimumScaleFactor(0.7)
                }
                Spacer()
                TimelineView(.periodic(from: .now, by: 1)) { tl in
                    Text(Scoring.timeString(session.seconds(at: tl.date)))
                        .scaledFont(20, weight: .bold, design: .rounded)
                        .monospacedDigit()
                        .foregroundStyle(Color.ink)
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack {
                    trustMeter
                    Spacer()
                    asksMeter
                }
                VStack(alignment: .leading, spacing: 4) {
                    trustMeter
                    asksMeter
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            // 大きい文字では、規則は本文と一緒に送れるようにする（証言が隠れないように）
            if !typeSize.isAccessibilitySize { ruleRow }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color.paper)
        .overlay(alignment: .bottom) { Rectangle().fill(Color.rule).frame(height: 1) }
    }

    /// 規則の一文と、見抜いた数
    private var ruleRow: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
        return layout {
            Text(verbatim: session.caseFile.rule.sentence)
                .font(.system(.caption, weight: .bold))
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(verbatim: foundLabel)
                .font(.system(.caption, weight: .black))
                .monospacedDigit()
                .foregroundStyle(Color.shu)
                .fixedSize()
        }
    }

    /// 勘違いの章は、嘘つきが 1 人だけなので「食い違い」と数える
    private var foundLabel: String {
        let found = session.foundCount, total = session.caseFile.liars.count
        return session.caseFile.rule == .mistake
            ? AppLanguage.tr("食い違い %lld/%lld", found, total)
            : AppLanguage.tr("嘘つき %lld/%lld", found, total)
    }

    private var caseLabel: String {
        switch route {
        case .chapter(let id):
            guard let found = Library.shared.locate(id) else { return "" }
            return AppLanguage.tr("%@ ・ 第%lld事件", Library.shared.title(of: found.chapter), found.position + 1)
        case .daily(let key), .dailyRecord(let key): return AppLanguage.tr("デイリー #%lld", DateKey.number(key))
        case .custom: return AppLanguage.tr("作った事件")
        case .archive, .maker: return ""
        }
    }

    // MARK: 本文

    /// 3 人以下で文字が標準域なら、人物を横に並べて 1 画面に収める
    private var compact: Bool { session.caseFile.persons.count <= 3 && typeSize <= .large }

    private func content(height: CGFloat) -> some View {
        Group {
            if compact { compactContent(height: height) } else { listContent }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RuledLines())
        .coordinateSpace(name: sheetSpace)
        .onPreferenceChange(ItemFramesKey.self) { frames = $0 }
        .overlay(alignment: .topLeading) { LinesLayer(session: session, frames: frames) }
    }

    private var clues: [Item] { session.caseFile.items.filter { $0.kind == .clue } }

    private func compactContent(height: CGFloat) -> some View {
        let faceHeight: CGFloat = height > 640 ? 118 : 88
        let clues = self.clues
        return VStack(alignment: .leading, spacing: 0) {
            introBlock(font: .subheadline)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            HStack(alignment: .top, spacing: 8) {
                ForEach(session.caseFile.persons) { person in
                    PersonColumn(person: person, session: session, frames: frames, faceHeight: faceHeight)
                }
            }
            .padding(.horizontal, 8)
            .background(alignment: .top) {
                // 夜の色の帯（顔と名前の後ろ）
                Color.night.frame(height: faceHeight + 40)
            }
            VStack(spacing: 8) {
                ForEach(Array(stride(from: 0, to: clues.count, by: 2)), id: \.self) { i in
                    HStack(alignment: .top, spacing: 8) {
                        ForEach(clues[i..<min(i + 2, clues.count)]) { item in
                            ClueCard(item: item, session: session, frames: frames, compact: true)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, 22)
            hint
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 16)
        }
    }

    private var listContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            if typeSize.isAccessibilitySize { ruleRow }
            introBlock(font: .body)
            ForEach(session.caseFile.persons) { person in
                PersonSection(person: person, session: session, frames: frames)
            }
            sectionTitle("現場の証拠", symbol: "magnifyingglass")
            VStack(spacing: 10) {
                ForEach(clues) { item in
                    ClueCard(item: item, session: session, frames: frames)
                }
            }
            hint
                .padding(.top, 8)
                .padding(.bottom, 40)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    /// 遊び方と、証言の言葉の意味
    private var hint: some View {
        VStack(spacing: 4) {
            Text("矛盾する2つを、タップ→タップ、または長押ししてドラッグで結ぶ")
            Text("嘘つきも、本当のことを言う場合があります。")
            Text("「一緒だった」は、ほかに人がいなかったという意味ではありません。「ずっと1人だった」「誰にも会っていない」は、その場所に自分だけだったという意味です。")
        }
        .font(.system(.caption))
        .foregroundStyle(Color.ink2)
        .frame(maxWidth: .infinity)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func introBlock(font: Font.TextStyle) -> some View {
        let c = session.caseFile
        let isFirst = c.id == "1-1"
        return VStack(alignment: .leading, spacing: compact ? 6 : 12) {
            Text(c.intro)
                .font(.system(font))
                .foregroundStyle(Color.ink)
                .lineSpacing(compact ? 2 : 5)
                .fixedSize(horizontal: false, vertical: true)
            if !c.coach.isEmpty {
                CoachNote(lines: c.coach, prominent: isFirst)
            }
        }
    }

    private func sectionTitle(_ text: LocalizedStringKey, symbol: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).font(.system(.subheadline, weight: .bold)).accessibilityHidden(true)
            Text(text).scaledFont(15)
        }
        .foregroundStyle(Color.ink2)
        .padding(.top, 6)
    }

    private var toast: some View {
        Group {
            if let m = session.message, session.isPlaying, !session.askingCulprit {
                Text(m)
                    .font(.system(.subheadline, weight: .bold))
                    .foregroundStyle(Color.warn)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Color.sheet))
                    .overlay(Capsule().strokeBorder(Color.warn, lineWidth: 1.5))
                    .shadow(color: .black.opacity(0.12), radius: 8, y: 3)
                    .padding(.bottom, 20)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.75), value: session.message)
        .allowsHitTesting(false)
    }

    // MARK: 記録・遷移

    private func record() {
        guard session.phase != .playing, !session.isPractice else { return }
        let solved = session.phase == .solved
        let seconds = session.seconds(at: .now)
        switch route {
        case .chapter(let id):
            ProgressStore.recordChapter(ctx, caseID: id, solved: solved, stars: session.stars, seconds: seconds)
        case .daily(let key), .dailyRecord(let key):
            ProgressStore.recordDaily(ctx, dateKey: key, solved: solved, stars: session.stars, seconds: seconds,
                                      asks: session.asksUsed, mistakes: session.mistakes,
                                      proofA: session.solvedPair?.a, proofB: session.solvedPair?.b)
        case .custom, .archive, .maker:
            return
        }
        GameCenterService.shared.report(ProgressStore.achievements(ctx))
    }

    private func goNext() {
        guard case .chapter(let id) = route, let next = Library.shared.next(after: id) else {
            router.path.removeAll()
            return
        }
        router.path = [.chapter(next.id)]
    }
}

// MARK: - 赤ペンメモ

struct CoachNote: View {
    let lines: [String]
    let prominent: Bool
    @State private var pulse = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if prominent {
                HStack(spacing: 6) {
                    Image(systemName: "pencil.tip").accessibilityHidden(true)
                    Text("赤ペンメモ")
                }
                .font(.system(.footnote, weight: .black))
                .foregroundStyle(Color.sheet)
                .padding(.horizontal, 10)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.shu))
            }
            ForEach(lines, id: \.self) { line in
                Text((prominent ? "" : "✎ ") + line)
                    .font(.system(prominent ? .subheadline : .footnote, weight: prominent ? .heavy : .semibold))
                    .foregroundStyle(Color.shu)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(prominent ? 10 : 0)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if prominent {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.shu.opacity(0.09))
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.shu, style: StrokeStyle(lineWidth: pulse ? 2.5 : 1.5, dash: [7, 4]))
            }
        }
        .rotationEffect(.degrees(prominent ? -0.8 : -0.5))
        .onAppear {
            guard prominent, !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { pulse = true }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 人物

private struct AskButton: View {
    let person: Person
    let session: CaseSession

    var body: some View {
        let enabled = session.asksLeft > 0 && session.isPlaying
        Button {
            session.ask(person: person.id)
        } label: {
            Label("もっと聞く", systemImage: "magnifyingglass")
                .font(.system(.caption, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(enabled ? Color.shu : Color.ink2)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Capsule().fill(Color.sheet))
                .overlay(Capsule().strokeBorder(enabled ? Color.shu : Color.rule, lineWidth: 1.5))
        }
        .buttonStyle(PressableStyle())
        .disabled(!enabled)
        .accessibilityLabel("\(person.name)にもっと聞く")
    }
}

/// 横並びの 1 人分：夜の帯の上に顔、直下に証言
struct PersonColumn: View {
    let person: Person
    let session: CaseSession
    let frames: [String: CGRect]
    let faceHeight: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let statements = session.visibleItems.filter { $0.kind == .statement && $0.speaker == person.id }
        VStack(spacing: 6) {
            VStack(spacing: 0) {
                FaceView(spec: session.caseFile.face(person.id), mood: session.mood(of: person.id))
                    .frame(maxWidth: .infinity)
                    .frame(height: faceHeight)
                    .overlay(alignment: .bottomTrailing) {
                        if let t = session.stamp(forPerson: person.id) {
                            StampView(text: t, size: 58).allowsHitTesting(false)
                        }
                    }
                VStack(spacing: 0) {
                    Text(person.name).font(.system(.footnote, weight: .black)).foregroundStyle(Color.white)
                    Text(person.role.isEmpty ? " " : person.role).font(.system(.caption2)).foregroundStyle(Color.white.opacity(0.75))
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(height: 34)
                .accessibilityElement(children: .combine)
            }
            ForEach(statements) { item in
                StatementBubble(item: item, session: session, frames: frames, compact: true)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.9, anchor: .top).combined(with: .opacity))
            }
            if session.hasHiddenLeft(for: person.id) {
                AskButton(person: person, session: session)
            }
        }
        .frame(maxWidth: .infinity)
        .animation(.spring(response: 0.4, dampingFraction: 0.78), value: statements.map(\.id))
    }
}

struct PersonSection: View {
    let person: Person
    let session: CaseSession
    let frames: [String: CGRect]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let statements = session.visibleItems.filter { $0.kind == .statement && $0.speaker == person.id }
        let stamp = session.stamp(forPerson: person.id)
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                FaceView(spec: session.caseFile.face(person.id), mood: session.mood(of: person.id))
                    .padding(.top, 4)
                    .frame(width: 60, height: 70)
                    .background(Color.night)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(alignment: .bottomTrailing) {
                        if let stamp {
                            StampView(text: stamp, size: 56).offset(x: 20, y: 8).allowsHitTesting(false)
                        }
                    }
                VStack(alignment: .leading, spacing: 1) {
                    Text(person.name).scaledFont(18).foregroundStyle(Color.ink)
                    if !person.role.isEmpty {
                        Text(person.role).font(.system(.footnote)).foregroundStyle(Color.ink2)
                    }
                }
                .padding(.leading, stamp == nil ? 0 : 16)
                Spacer()
                if session.hasHiddenLeft(for: person.id) {
                    AskButton(person: person, session: session)
                }
            }
            .zIndex(1)
            ForEach(statements) { item in
                StatementBubble(item: item, session: session, frames: frames)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.9, anchor: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.78), value: statements.map(\.id))
    }
}

// MARK: - カード

private struct CardChrome: ViewModifier {
    let id: String
    let session: CaseSession
    let dashed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let selected = session.selectedID == id || session.dragSourceID == id
        let target = session.dragTargetID == id
        let strong = selected || target || session.isMarked(id)
        content
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.sheet))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(
                        strong ? Color.shu : Color.rule,
                        style: StrokeStyle(lineWidth: strong ? 3 : 1.5, dash: dashed && !strong ? [5, 4] : []))
            )
            .shadow(color: selected ? Color.shu.opacity(0.28) : .black.opacity(0.05), radius: selected ? 8 : 2, y: 1)
            .scaleEffect(reduceMotion ? 1 : (selected ? 1.025 : (target ? 1.03 : 1)))
            .animation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.6), value: selected)
            .animation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.6), value: target)
    }
}

struct StatementBubble: View {
    let item: Item
    let session: CaseSession
    let frames: [String: CGRect]
    var compact = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            if !compact {
                Image(systemName: "quote.opening").accessibilityHidden(true)
                    .font(.system(.caption, weight: .bold))
                    .foregroundStyle(Color.ink2)
                    .padding(.top, 4)
            }
            Text(item.text)
                .font(.system(compact ? .footnote : .body, weight: compact ? .semibold : .regular))
                .foregroundStyle(Color.ink)
                .lineSpacing(compact ? 2 : 4)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, compact ? 8 : 14)
        .padding(.vertical, compact ? 9 : 12)
        .modifier(CardChrome(id: item.id, session: session, dashed: false))
        .connectable(id: item.id, session: session, frames: frames)
        .padding(.leading, compact ? 0 : 20)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(session.caseFile.person(item.speaker)?.name ?? "") \(item.text)"))
        .accessibilityAddTraits(session.selectedID == item.id ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default) { session.tap(item.id) }
    }
}

struct ClueCard: View {
    let item: Item
    let session: CaseSession
    let frames: [String: CGRect]
    var compact = false

    var body: some View {
        HStack(alignment: .top, spacing: compact ? 7 : 12) {
            ClueIconBox(symbol: ClueIconBox.symbol(for: item.label ?? ""), size: compact ? 30 : 42)
                .overlay {
                    if let t = session.stamp(forClue: item.id) {
                        StampView(text: t, size: compact ? 44 : 54).allowsHitTesting(false)
                    }
                }
            VStack(alignment: .leading, spacing: compact ? 1 : 3) {
                Text(item.label ?? AppLanguage.tr("証拠"))
                    .font(.system(compact ? .caption : .subheadline, weight: .black))
                    .foregroundStyle(Color.ink)
                Text(item.text)
                    .font(.system(compact ? .caption : .subheadline))
                    .foregroundStyle(Color.ink)
                    .lineSpacing(compact ? 1 : 3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(compact ? 8 : 12)
        .frame(maxHeight: compact ? .infinity : nil, alignment: .top)
        .modifier(CardChrome(id: item.id, session: session, dashed: true))
        .connectable(id: item.id, session: session, frames: frames)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(session.selectedID == item.id ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default) { session.tap(item.id) }
    }
}

// MARK: - どちらが嘘？・犯人はどちら？

/// 顔で 1 人を選ぶボタン
private struct PersonChoice: View {
    let caseFile: CaseFile
    let personID: String
    var mood: FaceMood = .calm
    var quote: String?
    var faceHeight: CGFloat = 96
    let label: String
    let action: () -> Void

    var body: some View {
        let p = caseFile.person(personID)
        Button(action: action) {
            VStack(spacing: 6) {
                FaceView(spec: caseFile.face(personID), mood: mood)
                    .frame(maxWidth: .infinity)
                    .frame(height: faceHeight)
                    .background(Color.night)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                Text(p?.name ?? "").scaledFont(18).foregroundStyle(Color.ink)
                if let role = p?.role, !role.isEmpty {
                    Text(role).font(.system(.caption)).foregroundStyle(Color.ink2)
                }
                if let quote {
                    Text(verbatim: AppLanguage.quote(quote))
                        .font(.system(.caption))
                        .foregroundStyle(Color.ink2)
                        .lineLimit(4)
                        .multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.sheet))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.rule, lineWidth: 1.5))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(label)
    }
}

struct WhoLiesSheet: View {
    let session: CaseSession
    let choice: PendingChoice

    var body: some View {
        ScrollView {
            sheetContent
        }
        .background(Color.paper)
    }

    private var sheetContent: some View {
        VStack(spacing: 16) {
            Text("どちらが嘘をついている？")
                .scaledFont(20)
                .foregroundStyle(Color.ink)
                .padding(.top, 24)
            Text("矛盾する2つの証言。嘘つきを選ぼう")
                .font(.system(.footnote))
                .foregroundStyle(Color.ink2)
            HStack(alignment: .top, spacing: 14) {
                option(choice.personA, itemID: choice.itemA)
                option(choice.personB, itemID: choice.itemB)
            }
            .padding(.horizontal, 16)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 20)
    }

    private func option(_ personID: String, itemID: String) -> some View {
        let name = session.caseFile.person(personID)?.name ?? ""
        return PersonChoice(caseFile: session.caseFile, personID: personID,
                            quote: session.caseFile.item(itemID)?.text ?? "",
                            label: AppLanguage.tr("%@が嘘つき", name)) {
            session.choose(person: personID)
        }
    }
}

/// whiteLie / mistake の最後の質問。画面の下に重ねる（証言を見返せるように）
struct CulpritPanel: View {
    let session: CaseSession

    var body: some View {
        // 見抜いた順がヒントにならないよう、人物の並びで出す
        let people = session.caseFile.persons.filter { session.foundLiars.contains($0.id) }
        VStack(spacing: 8) {
            Text(people.count > 2 ? "犯人は誰？" : "犯人はどちら？")
                .scaledFont(18)
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
            if let m = session.message {
                Text(m).font(.system(.footnote, weight: .bold)).foregroundStyle(Color.warn)
            }
            HStack(alignment: .top, spacing: 12) {
                ForEach(people) { p in
                    PersonChoice(caseFile: session.caseFile, personID: p.id, mood: .caught, faceHeight: 64,
                                 label: AppLanguage.tr("%@が犯人", p.name)) {
                        session.chooseCulprit(p.id)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(Color.paper)
        .overlay(alignment: .top) { Rectangle().fill(Color.shu).frame(height: 2) }
    }
}
