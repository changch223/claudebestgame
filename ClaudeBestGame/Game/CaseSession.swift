import Foundation
import CoreGraphics
import Observation
import SwiftUI

struct ItemPair: Hashable {
    var a: String
    var b: String
}

struct PendingChoice: Identifiable, Equatable {
    let id = UUID()
    var itemA: String
    var itemB: String
    var personA: String
    var personB: String
}

enum SessionPhase: Equatable {
    case playing
    case solved
    case failed
}

/// 見抜いた嘘（嘘つきが複数いる事件）
struct FoundLie: Equatable {
    var liar: String
    var pair: ItemPair
}

/// 1 事件のプレイ状態。タイマー・信用・聞き込み・選択状態・判定結果。
@Observable
final class CaseSession {
    static let maxTrust = 3
    static let maxAsks = 3

    let caseFile: CaseFile
    let solver: Solver
    /// 嘘つきが複数いる事件だけ
    let multiSolver: MultiSolver?
    let minAsks: Int
    /// 練習扱い（デイリーの 2 回目以降）。記録しない
    let isPractice: Bool

    private(set) var revealed: Set<String>
    private(set) var trust = CaseSession.maxTrust
    private(set) var mistakes = 0
    private(set) var asksUsed = 0
    private(set) var phase: SessionPhase = .playing

    var selectedID: String?
    var pendingChoice: PendingChoice?
    private(set) var solvedPair: ItemPair?
    private(set) var solveKind: SolveKind?
    private(set) var stampsVisible = false
    private(set) var showResult = false
    private(set) var found: [FoundLie] = []
    /// whiteLie / mistake：全員見抜いたあとの「犯人は誰？」
    private(set) var askingCulprit = false
    @ObservationIgnored private var proofCache: [String: (Item, Item)]?

    // 演出用
    private(set) var shakeIDs: Set<String> = []
    private(set) var shakeToken = 0
    private(set) var missLine: ItemPair?
    private(set) var missToken = 0
    private(set) var solveToken = 0
    private(set) var askToken = 0
    private(set) var message: String?
    var dragSourceID: String?
    var dragTargetID: String?
    var dragLocation: CGPoint?

    let startDate: Date
    private(set) var endDate: Date?

    /// - minAsks: 重いので、呼び出し側で別スレッドで計算して渡せる
    init(caseFile: CaseFile, isPractice: Bool = false, minAsks: Int? = nil, now: Date = .now) {
        self.caseFile = caseFile
        let multi = caseFile.rule == .single ? nil : MultiSolver(caseFile)
        self.multiSolver = multi
        self.solver = multi?.pairSolver ?? Solver(caseFile)
        self.minAsks = minAsks ?? Self.computeMinAsks(caseFile)
        self.isPractice = isPractice
        self.revealed = Set(caseFile.items.filter { !$0.hidden }.map(\.id))
        self.startDate = now
    }

    /// 既定の MainActor 隔離のままだと deinit が「隔離された deinit」になり、
    /// iOS 17/18 向けの後方互換実装（swift_task_deinitOnExecutorMainActorBackDeploy）で
    /// 解放時にクラッシュすることがある。解放時に触る状態はないので隔離しない。
    nonisolated deinit {}

    nonisolated static func computeMinAsks(_ c: CaseFile) -> Int {
        (c.rule == .single ? Solver(c).minAsks() : MultiSolver(c).minAsks()) ?? 0
    }

    // MARK: 参照

    var foundLiars: Set<String> { Set(found.map(\.liar)) }
    /// 見抜いた嘘つきの数（single は解決で 1）
    var foundCount: Int { caseFile.rule == .single ? (phase == .solved ? 1 : 0) : found.count }
    /// 操作を受け付けるか
    var canAct: Bool { isPlaying && pendingChoice == nil && !askingCulprit && !allFound }
    private var allFound: Bool { caseFile.rule != .single && found.count == caseFile.liars.count }

    /// 嘘つきごとの決め手。見抜いた組が別の嘘つきの証言との組なら、直接示す組に差し替える
    var liarProofs: [String: (Item, Item)] {
        if let proofCache { return proofCache }
        guard let multiSolver else { return [:] }
        var out: [String: (Item, Item)] = [:]
        for l in caseFile.liars {
            let proofs = multiSolver.proofs(of: l, revealed: caseFile.items)
            let mine = found.first { $0.liar == l }.flatMap { f in
                proofs.first { Set([$0.a, $0.b]) == Set([f.pair.a, f.pair.b]) }
            }
            let best = mine ?? proofs.first { p in
                [p.a, p.b].contains { caseFile.item($0)?.kind == .clue }
            } ?? proofs.first
            if let best, let a = caseFile.item(best.a), let b = caseFile.item(best.b) { out[l] = (a, b) }
        }
        proofCache = out
        return out
    }

    /// 顔の表情。解決するまでは誰でも同じ規則
    func mood(of person: String) -> FaceMood {
        if phase == .solved {
            return caseFile.liars.contains(person) ? .caught : .relieved
        }
        if foundLiars.contains(person) { return .caught }
        let touched = [selectedID, dragSourceID, dragTargetID].compactMap { $0 }
        return touched.contains { caseFile.item($0)?.speaker == person } ? .selected : .calm
    }

    /// 顔に重ねるスタンプ
    func stamp(forPerson person: String) -> String? {
        if caseFile.rule != .single {
            guard foundLiars.contains(person) else { return nil }
            return AppLanguage.tr(caseFile.rule.asksCulprit ? "事実と違う" : "虚偽")
        }
        guard stampsVisible, let p = solvedPair else { return nil }
        let mine = [p.a, p.b].compactMap { caseFile.item($0) }.contains { $0.speaker == person }
        guard mine else { return nil }
        return AppLanguage.tr(person == caseFile.culprit ? "虚偽" : "決め手")
    }

    /// 証拠に重ねるスタンプ
    func stamp(forClue id: String) -> String? {
        let pairs = caseFile.rule == .single ? (stampsVisible ? [solvedPair].compactMap { $0 } : []) : found.map(\.pair)
        return pairs.contains { $0.a == id || $0.b == id } ? AppLanguage.tr("決め手") : nil
    }

    /// 朱の枠で残すカード（見抜いた人の証言と、相手の証拠）
    func isMarked(_ id: String) -> Bool {
        if caseFile.rule == .single {
            return stampsVisible && (solvedPair?.a == id || solvedPair?.b == id)
        }
        return found.contains { f in
            guard f.pair.a == id || f.pair.b == id, let item = caseFile.item(id) else { return false }
            return item.kind == .clue || item.speaker == f.liar
        }
    }

    var asksLeft: Int { CaseSession.maxAsks - asksUsed }
    var isPlaying: Bool { phase == .playing }

    func seconds(at date: Date) -> Int {
        Int((endDate ?? date).timeIntervalSince(startDate))
    }

    var stars: Int {
        phase == .solved ? Scoring.stars(mistakes: mistakes, asks: asksUsed, minAsks: minAsks) : 0
    }

    var visibleItems: [Item] { caseFile.items.filter { revealed.contains($0.id) } }

    func hasHiddenLeft(for person: String) -> Bool {
        caseFile.items.contains { $0.speaker == person && $0.hidden && !revealed.contains($0.id) }
    }

    /// 結果画面に出す「決め手の 2 つ」。解決した組、なければ全開示時の決め手
    var decisivePair: (Item, Item)? {
        if let p = solvedPair, let a = caseFile.item(p.a), let b = caseFile.item(p.b) { return (a, b) }
        return DailyGenerator.bestProof(caseFile, solver: solver)
    }

    // MARK: 操作

    func tap(_ id: String) {
        guard canAct, revealed.contains(id) else { return }
        message = nil
        guard let first = selectedID else {
            selectedID = id
            return
        }
        if first == id {
            selectedID = nil
        } else {
            selectedID = nil
            connect(first, id)
        }
    }

    func ask(person: String) {
        guard canAct, asksLeft > 0,
              let item = caseFile.items.first(where: { $0.speaker == person && $0.hidden && !revealed.contains($0.id) }) else { return }
        asksUsed += 1
        askToken += 1
        revealed.insert(item.id)
        announce(AppLanguage.tr("%@の証言。%@", caseFile.person(person)?.name ?? "", item.text))
    }

    func beginDrag(from id: String) {
        guard canAct, revealed.contains(id) else { return }
        selectedID = nil
        message = nil
        dragSourceID = id
    }

    func endDrag(dropOn target: String?) {
        guard let source = dragSourceID else { return }
        dragSourceID = nil
        dragTargetID = nil
        dragLocation = nil
        guard isPlaying, pendingChoice == nil else { return }
        if let target, target != source { connect(source, target) }
    }

    func connect(_ idA: String, _ idB: String) {
        guard canAct, let a = caseFile.item(idA), let b = caseFile.item(idB) else { return }
        if caseFile.rule != .single { return connectMulti(a, b) }
        switch Judge.judge(a, b, solver: solver) {
        case .miss(let reason):
            registerMiss(a.id, b.id, reason: reason)
        case .solved(let kind):
            solve(a.id, b.id, kind: kind)
        case .askWhoLies(let pa, let pb):
            pendingChoice = PendingChoice(itemA: a.id, itemB: b.id, personA: pa, personB: pb)
            announce(AppLanguage.tr("この2つは矛盾しています。どちらが嘘をついているか選んでください"))
        }
    }

    /// 「どちらが嘘？」の回答
    func choose(person: String) {
        guard let p = pendingChoice else { return }
        pendingChoice = nil
        if caseFile.rule != .single {
            switch Judge.resolveMultiChoice(person, in: caseFile) {
            case .exposed(let liar): expose(liar, p.itemA, p.itemB)
            case .miss(let reason): registerMiss(p.itemA, p.itemB, reason: reason)
            case .askWhoLies, .alreadyKnown: break
            }
            return
        }
        switch Judge.resolveChoice(person, in: caseFile) {
        case .solved(let kind): solve(p.itemA, p.itemB, kind: kind)
        case .miss(let reason): registerMiss(p.itemA, p.itemB, reason: reason)
        case .askWhoLies: break
        }
    }

    /// 「犯人は誰？」の回答
    func chooseCulprit(_ person: String) {
        guard isPlaying, askingCulprit else { return }
        if person == caseFile.culprit {
            askingCulprit = false
            finishSolved()
        } else {
            registerMiss(nil, nil, reason: .wrongCulprit)
            if phase == .failed { askingCulprit = false }
        }
    }

    // MARK: 内部

    private func connectMulti(_ a: Item, _ b: Item) {
        switch Judge.judgeMulti(a, b, found: foundLiars, solver: solver) {
        case .miss(let reason):
            registerMiss(a.id, b.id, reason: reason)
        case .exposed(let liar):
            expose(liar, a.id, b.id)
        case .askWhoLies(let pa, let pb):
            pendingChoice = PendingChoice(itemA: a.id, itemB: b.id, personA: pa, personB: pb)
            announce(AppLanguage.tr("この2つは矛盾しています。どちらが嘘をついているか選んでください"))
        case .alreadyKnown:
            show(AppLanguage.tr("その嘘はもう見抜いた"))
        }
    }

    private func expose(_ liar: String, _ a: String, _ b: String) {
        found.append(FoundLie(liar: liar, pair: ItemPair(a: a, b: b)))
        message = nil
        if found.count < caseFile.liars.count {
            solveToken += 1
            show(AppLanguage.tr("嘘を見抜いた。あと%lld人", caseFile.liars.count - found.count))
        } else if caseFile.rule.asksCulprit {
            solveToken += 1
            schedule(after: 0.9) { s in
                guard s.isPlaying else { return }
                s.askingCulprit = true
                s.announce(AppLanguage.tr("犯人は誰？"))
            }
        } else {
            finishSolved()
        }
    }

    private func finishSolved() {
        phase = .solved
        endDate = .now
        message = nil
        stampsVisible = true
        solveKind = nil
        solveToken += 1
        announce(AppLanguage.tr("事件解決"))
        schedule(after: 1.2) { $0.showResult = true }
    }

    private func show(_ msg: String) {
        message = msg
        announce(msg)
        schedule(after: 2.4) { s in if s.message == msg { s.message = nil } }
    }

    private func registerMiss(_ a: String?, _ b: String?, reason: MissReason) {
        mistakes += 1
        trust -= 1
        missToken += 1
        shakeIDs = Set([a, b].compactMap { $0 })
        shakeToken += 1
        let line = a.flatMap { a in b.map { ItemPair(a: a, b: $0) } }
        missLine = line
        let key: String
        switch reason {
        case .wrongLiar: key = "嘘をついているのはその人ではない"
        case .wrongCulprit: key = "犯人はその人ではない"
        case .noConflict, .unexpected: key = "この2つは矛盾していない"
        }
        let msg = AppLanguage.tr(key)
        message = msg
        announce(AppLanguage.tr("ミス。%@。信用は残り%lld", msg, max(trust, 0)))
        schedule(after: 2.4) { s in if s.message == msg { s.message = nil } }
        if trust <= 0 {
            phase = .failed
            endDate = .now
            announce(AppLanguage.tr("迷宮入り。信用を失いました"))
            schedule(after: 1.1) { $0.showResult = true }
        }
        schedule(after: 0.7) { s in
            if s.missLine == line { s.missLine = nil }
        }
    }

    private func solve(_ a: String, _ b: String, kind: SolveKind) {
        solvedPair = ItemPair(a: a, b: b)
        solveKind = kind
        phase = .solved
        endDate = .now
        message = nil
        announce(AppLanguage.tr("事件解決"))
        // 赤線（0.45s）→ スタンプ + 触覚 → 0.8 秒後に結果画面
        schedule(after: 0.45) { s in
            s.stampsVisible = true
            s.solveToken += 1
        }
        schedule(after: 0.45 + 0.8) { $0.showResult = true }
    }

    /// 途中離脱（デイリーを諦めて迷宮入りにする）
    func forfeit() {
        guard isPlaying else { return }
        pendingChoice = nil
        askingCulprit = false
        selectedID = nil
        phase = .failed
        endDate = .now
        announce(AppLanguage.tr("迷宮入り"))
    }

    private func announce(_ text: String) {
        AccessibilityNotification.Announcement(text).post()
    }

    private func schedule(after seconds: Double, _ body: @escaping (CaseSession) -> Void) {
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            if let self { body(self) }
        }
    }
}
