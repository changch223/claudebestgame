import Foundation
import SwiftData
import os

enum ProgressStore {
    static let storeName = "WhoIsLying.store"
    private static let logger = Logger(subsystem: "CHIA.ClaudeBestGame", category: "ProgressStore")

    /// 旧スキーマと衝突しない新しいストアファイルを使う
    static func makeContainer() -> ModelContainer {
        if DebugFlags.inMemory {
            let c = makeInMemoryContainer()
            seedStreakIfNeeded(ModelContext(c))
            return c
        }
        let schema = Schema([CaseResult.self, DailyResult.self])
        let dir = URL.applicationSupportDirectory
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let config = ModelConfiguration(schema: schema, url: dir.appending(path: storeName))
        do {
            return try ModelContainer(for: schema, configurations: config)
        } catch {
            logger.error("ModelContainer の作成に失敗。インメモリにフォールバック: \(String(describing: error))")
        }
        let mem = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try! ModelContainer(for: schema, configurations: mem)
    }

    /// `-UITestSeedStreak N`：今日の前日から遡って N 日分の解決記録を入れる（DEBUG のみ）
    static func seedStreakIfNeeded(_ ctx: ModelContext) {
        let n = DebugFlags.seedStreak
        guard n > 0 else { return }
        var day = DateKey.previous(DateKey.today())
        for i in 0..<n {
            ctx.insert(DailyResult(dateKey: day, number: DateKey.number(day), solved: true, stars: 3,
                                   seconds: 40 + i * 7, asks: 1, mistakes: 0))
            day = DateKey.previous(day)
        }
        save(ctx)
    }

    static func makeInMemoryContainer() -> ModelContainer {
        let schema = Schema([CaseResult.self, DailyResult.self])
        let mem = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try! ModelContainer(for: schema, configurations: mem)
    }

    // MARK: 本編

    static func recordChapter(_ ctx: ModelContext, caseID: String, solved: Bool, stars: Int, seconds: Int) {
        let existing = (try? ctx.fetch(FetchDescriptor<CaseResult>(predicate: #Predicate { $0.caseID == caseID })))?.first
        let r = existing ?? {
            let n = CaseResult(caseID: caseID)
            ctx.insert(n)
            return n
        }()
        r.attempts += 1
        if solved {
            if !r.solved || stars > r.bestStars { r.bestStars = stars }
            if !r.solved || seconds < r.bestSeconds { r.bestSeconds = seconds }
            r.solved = true
        }
        save(ctx)
    }

    /// 本編もデイリーも記録が無いか
    static func isEmpty(_ ctx: ModelContext) -> Bool {
        let cases = (try? ctx.fetchCount(FetchDescriptor<CaseResult>())) ?? 0
        let daily = (try? ctx.fetchCount(FetchDescriptor<DailyResult>())) ?? 0
        return cases == 0 && daily == 0
    }

    /// 解決済みの本編の事件 ID
    static func solvedCaseIDs(_ ctx: ModelContext) -> Set<String> {
        Set(((try? ctx.fetch(FetchDescriptor<CaseResult>())) ?? []).filter(\.solved).map(\.caseID))
    }

    static func dailyResults(_ ctx: ModelContext) -> [DailyResult] {
        (try? ctx.fetch(FetchDescriptor<DailyResult>())) ?? []
    }

    /// 通算の解決件数（本編 + 毎日・過去の事件）
    static func totalSolved(_ ctx: ModelContext) -> Int {
        solvedCaseIDs(ctx).count + dailyResults(ctx).filter(\.solved).count
    }

    static func achievements(_ ctx: ModelContext) -> Set<GameCenterService.Achievement> {
        GameCenterService.earned(totalSolved: totalSolved(ctx),
                                 streak: Streak.current(results: dailyResults(ctx), today: DateKey.today()),
                                 solvedCases: solvedCaseIDs(ctx), allCases: Set(Library.shared.allCases.map(\.id)))
    }

    // MARK: デイリー

    static func dailyResult(_ ctx: ModelContext, dateKey: String) -> DailyResult? {
        (try? ctx.fetch(FetchDescriptor<DailyResult>(predicate: #Predicate { $0.dateKey == dateKey })))?.first
    }

    /// 1 日 1 回のみ記録。すでにあれば何もしない（再挑戦は練習扱い）。記録したら true
    @discardableResult
    static func recordDaily(_ ctx: ModelContext, dateKey: String, solved: Bool, stars: Int, seconds: Int, asks: Int, mistakes: Int,
                            proofA: String? = nil, proofB: String? = nil, playedOn: String = DateKey.today()) -> Bool {
        guard dailyResult(ctx, dateKey: dateKey) == nil else { return false }
        ctx.insert(DailyResult(dateKey: dateKey, number: DateKey.number(dateKey), solved: solved,
                               stars: stars, seconds: seconds, asks: asks, mistakes: mistakes,
                               proofA: proofA, proofB: proofB, playedOn: playedOn))
        save(ctx)
        return true
    }

    private static func save(_ ctx: ModelContext) {
        do { try ctx.save() } catch { logger.error("save に失敗: \(String(describing: error))") }
    }

    static func resetAll(_ ctx: ModelContext) {
        try? ctx.delete(model: CaseResult.self)
        try? ctx.delete(model: DailyResult.self)
        save(ctx)
    }
}
