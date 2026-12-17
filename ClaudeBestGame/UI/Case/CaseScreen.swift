import SwiftUI
import SwiftData

/// 経路から事件を解決し、セッションを作って CaseView に渡す
struct CaseScreen: View {
    let route: Route
    @Environment(\.modelContext) private var ctx
    @Environment(Router.self) private var router
    @State private var session: CaseSession?
    @State private var attempt = 0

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
                Button {
                    router.path.removeAll()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(.body, weight: .bold))
                        .foregroundStyle(Color.ink)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(Color.sheet))
                        .overlay(Circle().strokeBorder(Color.rule, lineWidth: 1))
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("ホームへ戻る")
                .padding(.leading, 16)
                .padding(.top, 10)
            }
        }
        .task {
            if session == nil { session = await makeSession() }
        }
    }

    /// デイリーの生成は数十 ms〜数秒かかることがあるので、メインスレッド外で行う（結果はメモリにキャッシュ）
    private func makeSession() async -> CaseSession {
        switch route {
        case .chapter(let id):
            let file = Library.shared.chapter1Cases.first { $0.id == id } ?? Library.shared.chapter1Cases[0]
            return CaseSession(caseFile: file)
        case .daily(let key), .dailyRecord(let key):
            let file = await Task.detached(priority: .userInitiated) {
                DailyGenerator.cached(dateKey: key).caseFile
            }.value
            return CaseSession(caseFile: file, isPractice: practice())
        }
    }

    private func retry() {
        guard let old = session else { return }
        attempt += 1
        session = CaseSession(caseFile: old.caseFile, isPractice: practice())
    }

    /// デイリーは、その日の記録がすでにあれば練習（保存しない）
    private func practice() -> Bool {
        guard case .daily(let key) = route else { return false }
        return ProgressStore.dailyResult(ctx, dateKey: key) != nil
    }
}

struct CaseView: View {
    let session: CaseSession
    let route: Route
    let onRetry: () -> Void

    @Environment(Router.self) private var router
    @Environment(\.modelContext) private var ctx
    @AppStorage(SettingsKey.haptics) private var haptics = true
    @State private var frames: [String: CGRect] = [:]
    @State private var confirmingLeave = false

    var body: some View {
        @Bindable var session = session
        ZStack {
            VStack(spacing: 0) {
                header
                ScrollView {
                    content
                }
                .scrollDisabled(session.dragSourceID != nil)
                .scrollIndicators(.hidden)
            }
            .overlay(alignment: .bottom) { toast }

            if session.showResult {
                ResultView(session: session, route: route, isPractice: session.isPractice,
                           onRetry: onRetry, onHome: { router.path.removeAll() }, onNext: goNext)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    .zIndex(1)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: session.showResult)
        .sheet(item: $session.pendingChoice) { choice in
            WhoLiesSheet(session: session, choice: choice)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .interactiveDismissDisabled()
        }
        .confirmationDialog("やめると今日の事件は迷宮入りとして記録されます", isPresented: $confirmingLeave, titleVisibility: .visible) {
            Button("やめて迷宮入りにする", role: .destructive) {
                session.forfeit()
                record()
                router.path.removeAll()
            }
            Button("続ける", role: .cancel) {}
        }
        .onChange(of: session.phase) { record() }
        // 触覚
        .sensoryFeedback(.selection, trigger: session.selectedID) { _, new in haptics && new != nil }
        .sensoryFeedback(.impact(weight: .medium), trigger: session.dragSourceID) { _, new in haptics && new != nil }
        .sensoryFeedback(.selection, trigger: session.dragTargetID) { _, new in haptics && new != nil }
        .sensoryFeedback(.error, trigger: session.missToken) { _, _ in haptics }
        .sensoryFeedback(.success, trigger: session.solveToken) { _, _ in haptics }
        .sensoryFeedback(.impact(flexibility: .soft), trigger: session.askToken) { _, _ in haptics }
    }

    private var isDaily: Bool { if case .daily = route { return true } else { return false } }

    // MARK: ヘッダー

    private var header: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                Button {
                    if isDaily && !session.isPractice && session.isPlaying {
                        confirmingLeave = true
                    } else {
                        router.path.removeAll()
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(.body, weight: .bold))
                        .foregroundStyle(Color.ink)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(Color.sheet))
                        .overlay(Circle().strokeBorder(Color.rule, lineWidth: 1))
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("ホームへ戻る")

                VStack(alignment: .leading, spacing: 0) {
                    Text(caseLabel)
                        .font(.system(.caption, weight: .bold))
                        .foregroundStyle(Color.ink2)
                    Text(session.caseFile.title)
                        .scaledFont(19)
                        .foregroundStyle(Color.ink)
                        .lineLimit(1)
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
            HStack {
                HStack(spacing: 6) {
                    Text("信用").font(.system(.caption, weight: .bold)).foregroundStyle(Color.ink2)
                    ForEach(0..<CaseSession.maxTrust, id: \.self) { i in
                        Image(systemName: i < session.trust ? "circle.fill" : "circle")
                            .font(.system(.subheadline))
                            .foregroundStyle(i < session.trust ? Color.shu : Color.ink2)
                            .scaleEffect(i < session.trust ? 1 : 0.8)
                    }
                }
                .animation(.spring(response: 0.3, dampingFraction: 0.5), value: session.trust)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("信用 残り \(session.trust)")
                Spacer()
                HStack(spacing: 4) {
                    Text("聞き込み").font(.system(.caption, weight: .bold)).foregroundStyle(Color.ink2)
                    ForEach(0..<CaseSession.maxAsks, id: \.self) { i in
                        Image(systemName: "magnifyingglass")
                            .font(.system(.subheadline, weight: .bold))
                            .foregroundStyle(i < session.asksLeft ? Color.ink : Color.rule)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("聞き込み 残り \(session.asksLeft)")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.paper)
        .overlay(alignment: .bottom) { Rectangle().fill(Color.rule).frame(height: 1) }
    }

    private var caseLabel: LocalizedStringKey {
        switch route {
        case .chapter: return "第1章 ひとりの嘘 ・ 第\(session.caseFile.index)事件"
        case .daily(let key), .dailyRecord(let key): return "デイリー #\(DateKey.number(key))"
        }
    }

    // MARK: 本文

    private var content: some View {
        let c = session.caseFile
        let clues = c.items.filter { $0.kind == .clue }
        return VStack(alignment: .leading, spacing: 18) {
            introBlock
            ForEach(c.persons) { person in
                PersonSection(person: person, session: session, frames: frames)
            }
            sectionTitle("現場の証拠", symbol: "magnifyingglass")
            VStack(spacing: 10) {
                ForEach(clues) { item in
                    ClueCard(item: item, session: session, frames: frames)
                }
            }
            Text("矛盾する2つを、タップ→タップ、または長押ししてドラッグで結ぶ")
                .font(.system(.caption))
                .foregroundStyle(Color.ink2)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)
                .padding(.bottom, 40)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RuledLines())
        .coordinateSpace(name: sheetSpace)
        .onPreferenceChange(ItemFramesKey.self) { frames = $0 }
        .overlay(alignment: .topLeading) { LinesLayer(session: session, frames: frames) }
    }

    private var introBlock: some View {
        let c = session.caseFile
        let isFirst = c.index == 1 && !isDaily
        return VStack(alignment: .leading, spacing: 12) {
            Text(c.intro)
                .font(.system(.body))
                .foregroundStyle(Color.ink)
                .lineSpacing(5)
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
            if let m = session.message, session.isPlaying {
                Text(m)
                    .font(.system(.subheadline, weight: .bold))
                    .foregroundStyle(Color.warn)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Color.sheet))
                    .overlay(Capsule().strokeBorder(Color.warn, lineWidth: 1.5))
                    .shadow(color: .black.opacity(0.12), radius: 8, y: 3)
                    .padding(.bottom, 20)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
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
        }
    }

    private func goNext() {
        let cases = Library.shared.chapter1Cases
        guard case .chapter(let id) = route, let i = cases.firstIndex(where: { $0.id == id }), i + 1 < cases.count else {
            router.path.removeAll()
            return
        }
        router.path.removeAll()
        router.path.append(.chapter(cases[i + 1].id))
    }
}

// MARK: - 赤ペンメモ

struct CoachNote: View {
    let lines: [String]
    let prominent: Bool
    @State private var pulse = false

    var body: some View {
        VStack(alignment: .leading, spacing: prominent ? 8 : 4) {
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
                    .font(.system(prominent ? .headline : .subheadline, weight: prominent ? .heavy : .semibold))
                    .foregroundStyle(Color.shu)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(prominent ? 14 : 0)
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
            guard prominent else { return }
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { pulse = true }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 人物

struct PersonSection: View {
    let person: Person
    let session: CaseSession
    let frames: [String: CGRect]

    var body: some View {
        let statements = session.visibleItems.filter { $0.kind == .statement && $0.speaker == person.id }
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                AvatarView(name: person.name, size: 44)
                VStack(alignment: .leading, spacing: 1) {
                    Text(person.name).scaledFont(18).foregroundStyle(Color.ink)
                    Text(person.role).font(.system(.footnote)).foregroundStyle(Color.ink2)
                }
                Spacer()
                if session.hasHiddenLeft(for: person.id) {
                    askButton
                }
            }
            ForEach(statements) { item in
                StatementBubble(item: item, session: session, frames: frames)
                    .transition(.scale(scale: 0.9, anchor: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.78), value: statements.map(\.id))
    }

    private var askButton: some View {
        let enabled = session.asksLeft > 0 && session.isPlaying
        return Button {
            session.ask(person: person.id)
        } label: {
            Label("もっと聞く", systemImage: "magnifyingglass")
                .font(.system(.footnote, weight: .bold))
                .foregroundStyle(enabled ? Color.shu : Color.ink2)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule().fill(Color.sheet))
                .overlay(Capsule().strokeBorder(enabled ? Color.shu : Color.rule, lineWidth: 1.5))
        }
        .buttonStyle(PressableStyle())
        .disabled(!enabled)
        .accessibilityLabel("\(person.name)にもっと聞く")
    }
}

// MARK: - カード

private func stampText(for item: Item, in session: CaseSession) -> String? {
    guard session.stampsVisible, let p = session.solvedPair, item.id == p.a || item.id == p.b else { return nil }
    let c = session.caseFile
    if c.isCulpritStatement(item) {
        // 自己矛盾で両方犯人なら、後ろ側は「決め手」
        if let other = c.item(item.id == p.a ? p.b : p.a), c.isCulpritStatement(other), item.id == p.b { return AppLanguage.tr("決め手") }
        return AppLanguage.tr("虚偽")
    }
    return AppLanguage.tr("決め手")
}

private struct CardChrome: ViewModifier {
    let id: String
    let session: CaseSession
    let dashed: Bool

    func body(content: Content) -> some View {
        let selected = session.selectedID == id || session.dragSourceID == id
        let target = session.dragTargetID == id
        content
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.sheet))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(
                        selected || target ? Color.shu : Color.rule,
                        style: StrokeStyle(lineWidth: selected || target ? 3 : 1.5, dash: dashed && !(selected || target) ? [5, 4] : []))
            )
            .shadow(color: selected ? Color.shu.opacity(0.28) : .black.opacity(0.05), radius: selected ? 8 : 2, y: 1)
            .scaleEffect(selected ? 1.025 : (target ? 1.03 : 1))
            .animation(.spring(response: 0.28, dampingFraction: 0.6), value: selected)
            .animation(.spring(response: 0.28, dampingFraction: 0.6), value: target)
            .overlay(alignment: .topTrailing) {
                if let t = stampText(for: itemOf(id), in: session) {
                    StampView(text: t)
                        .offset(x: 10, y: -26)
                        .allowsHitTesting(false)
                }
            }
    }

    private func itemOf(_ id: String) -> Item {
        session.caseFile.item(id) ?? Item(id: id, kind: .clue, text: "")
    }
}

struct StatementBubble: View {
    let item: Item
    let session: CaseSession
    let frames: [String: CGRect]

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "quote.opening").accessibilityHidden(true)
                .font(.system(.caption, weight: .bold))
                .foregroundStyle(Color.ink2)
                .padding(.top, 4)
            Text(item.text)
                .font(.system(.body))
                .foregroundStyle(Color.ink)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .modifier(CardChrome(id: item.id, session: session, dashed: false))
        .connectable(id: item.id, session: session, frames: frames)
        .padding(.leading, 20)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(session.selectedID == item.id ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default) { session.tap(item.id) }
    }
}

struct ClueCard: View {
    let item: Item
    let session: CaseSession
    let frames: [String: CGRect]

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ClueIconBox(symbol: ClueIconBox.symbol(for: item.label ?? ""), size: 42)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.label ?? AppLanguage.tr("証拠"))
                    .font(.system(.subheadline, weight: .black))
                    .foregroundStyle(Color.ink)
                Text(item.text)
                    .font(.system(.subheadline))
                    .foregroundStyle(Color.ink)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .modifier(CardChrome(id: item.id, session: session, dashed: true))
        .connectable(id: item.id, session: session, frames: frames)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(session.selectedID == item.id ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default) { session.tap(item.id) }
    }
}

// MARK: - どちらが嘘？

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
        VStack(spacing: 18) {
            Text("どちらが嘘をついている？")
                .scaledFont(20)
                .foregroundStyle(Color.ink)
                .padding(.top, 24)
            Text("矛盾する2つの証言。嘘つきを選ぼう")
                .font(.system(.footnote))
                .foregroundStyle(Color.ink2)
            HStack(spacing: 14) {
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
        let p = session.caseFile.person(personID)
        let text = session.caseFile.item(itemID)?.text ?? ""
        return Button {
            session.choose(person: personID)
        } label: {
            VStack(spacing: 8) {
                AvatarView(name: p?.name ?? "?", size: 76)
                Text(p?.name ?? "").scaledFont(18).foregroundStyle(Color.ink)
                Text(p?.role ?? "").font(.system(.caption)).foregroundStyle(Color.ink2)
                Text(verbatim: AppLanguage.quote(text))
                    .font(.system(.caption))
                    .foregroundStyle(Color.ink2)
                    .lineLimit(3)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .padding(.horizontal, 8)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.sheet))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.rule, lineWidth: 1.5))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("\(p?.name ?? "")が嘘つき")
    }
}
