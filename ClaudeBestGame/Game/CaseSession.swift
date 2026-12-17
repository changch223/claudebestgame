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

/// 1 事件のプレイ状態。タイマー・信用・聞き込み・選択状態・判定結果。
@Observable
final class CaseSession {
    static let maxTrust = 3
    static let maxAsks = 3

    let caseFile: CaseFile
    let solver: Solver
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

    init(caseFile: CaseFile, isPractice: Bool = false, now: Date = .now) {
        self.caseFile = caseFile
        self.solver = Solver(caseFile)
        self.minAsks = solver.minAsks() ?? 0
        self.isPractice = isPractice
        self.revealed = Set(caseFile.items.filter { !$0.hidden }.map(\.id))
        self.startDate = now
    }

    /// 既定の MainActor 隔離のままだと deinit が「隔離された deinit」になり、
    /// iOS 17/18 向けの後方互換実装（swift_task_deinitOnExecutorMainActorBackDeploy）で
    /// 解放時にクラッシュすることがある。解放時に触る状態はないので隔離しない。
    nonisolated deinit {}

    // MARK: 参照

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
        guard isPlaying, pendingChoice == nil, revealed.contains(id) else { return }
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
        guard isPlaying, asksLeft > 0,
              let item = caseFile.items.first(where: { $0.speaker == person && $0.hidden && !revealed.contains($0.id) }) else { return }
        asksUsed += 1
        askToken += 1
        revealed.insert(item.id)
        announce(AppLanguage.tr("%@の証言。%@", caseFile.person(person)?.name ?? "", item.text))
    }

    func beginDrag(from id: String) {
        guard isPlaying, pendingChoice == nil, revealed.contains(id) else { return }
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
        guard isPlaying, pendingChoice == nil, let a = caseFile.item(idA), let b = caseFile.item(idB) else { return }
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
        switch Judge.resolveChoice(person, in: caseFile) {
        case .solved(let kind): solve(p.itemA, p.itemB, kind: kind)
        case .miss(let reason): registerMiss(p.itemA, p.itemB, reason: reason)
        case .askWhoLies: break
        }
    }

    // MARK: 内部

    private func registerMiss(_ a: String, _ b: String, reason: MissReason) {
        mistakes += 1
        trust -= 1
        missToken += 1
        shakeIDs = [a, b]
        shakeToken += 1
        missLine = ItemPair(a: a, b: b)
        let msg = AppLanguage.tr(reason == .wrongLiar ? "嘘をついているのはその人ではない" : "この2つは矛盾していない")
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
            if s.missLine == ItemPair(a: a, b: b) { s.missLine = nil }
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
