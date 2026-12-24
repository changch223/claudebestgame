import SwiftUI
import SwiftData

enum Route: Hashable {
    case chapter(String)   // case id
    case daily(String)     // dateKey
    case dailyRecord(String) // 記録済みの結果
    case custom(String)    // 作った事件のリンクのペイロード
    case archive           // 過去の事件
    case maker             // 事件を作る
}

@Observable
final class Router {
    var path: [Route] = []
    var showSettings = false
    var showPurchase = false
    var brokenLink = false
    /// 進行中のデイリーを開いている（離れると迷宮入り）
    var confirmRoute: Route?
    /// 確認待ちのリンク
    var pendingLink: URL?
    var leaveConfirmed = false

    nonisolated deinit {}
}

/// 同梱コンテンツ（本編と、事件づくりの部品）
@MainActor
final class Library {
    static let shared = Library()
    let chapters: [Chapter]
    let parts: CustomParts?

    private init() {
        chapters = CaseLoader.loadChapters()
        parts = CaseLoader.data("custom").flatMap(CustomParts.decode)
    }

    var allCases: [CaseFile] { chapters.flatMap(\.cases) }

    /// 章と、章の中の位置
    func locate(_ id: String) -> (chapter: Chapter, position: Int)? {
        for ch in chapters {
            if let i = ch.cases.firstIndex(where: { $0.id == id }) { return (ch, i) }
        }
        return nil
    }

    func next(after id: String) -> CaseFile? {
        let all = allCases
        guard let i = all.firstIndex(where: { $0.id == id }), i + 1 < all.count else { return nil }
        return all[i + 1]
    }

    func unlock(_ id: String, solved: Set<String>, purchased: Bool) -> Unlock {
        if DebugFlags.unlockAll { return .open }
        guard let (ch, i) = locate(id) else { return .needsPrevious }
        return Unlock.state(chapter: ch.chapter, position: i,
                            previousSolved: i > 0 && solved.contains(ch.cases[i - 1].id), purchased: purchased)
    }

    func title(of chapter: Chapter) -> String {
        AppLanguage.tr("第%lld章 %@", chapter.chapter, chapter.title)
    }
}

@main
struct WhoIsLyingApp: App {
    private let container = ProgressStore.makeContainer()
    @State private var router = Router()
    @State private var purchases = PurchaseStore()

    init() {
        UserDefaults.standard.register(defaults: [SettingsKey.haptics: true, SettingsKey.sound: true,
                                                  SettingsKey.reminderMinutes: DailyReminder.defaultMinutes])
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(router)
                .environment(purchases)
                .environment(\.locale, AppLanguage.locale)
                .modelContainer(container)
                .task { await purchases.load() }
        }
    }
}

struct RootView: View {
    @Environment(Router.self) private var router
    @Environment(\.modelContext) private var ctx

    var body: some View {
        @Bindable var router = router
        NavigationStack(path: $router.path) {
            HomeView()
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .dailyRecord(let key):
                        DailyRecordView(dateKey: key)
                            .id(route)
                            .toolbar(.hidden, for: .navigationBar)
                    case .archive:
                        ArchiveView()
                    case .maker:
                        MakerView()
                    case .chapter, .daily, .custom:
                        CaseScreen(route: route)
                            .id(route)
                            .toolbar(.hidden, for: .navigationBar)
                    }
                }
        }
        .tint(Color.shu)
        .sheet(isPresented: $router.showPurchase) { PurchaseView() }
        .alert("このリンクは開けません", isPresented: $router.brokenLink) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("リンクが壊れているか、新しい版のアプリで作られたものです。")
        }
        .onOpenURL(perform: open)
        .onChange(of: router.leaveConfirmed) { _, confirmed in
            guard confirmed else { return }
            let url = router.pendingLink
            router.leaveConfirmed = false
            router.pendingLink = nil
            router.confirmRoute = nil
            if let url { open(url) }
        }
        .onAppear {
            firstLaunch()
            openDebugScreen()
            GameCenterService.shared.authenticate()
        }
        #if DEBUG
        // `-UITestLink wholies://d/5`：画面を開いて 6 秒後にリンクを受け取ったことにする
        .task {
            guard let s = UserDefaults.standard.string(forKey: "UITestLink"), let url = URL(string: s) else { return }
            try? await Task.sleep(for: .seconds(6))
            open(url)
        }
        #endif
    }

    // MARK: URL

    private func open(_ url: URL) {
        guard let link = DeepLink(url: url) else { return }
        // いま解いている事件へのリンクなら、そのまま続ける
        if let key = dailyKey(link), router.path.last == .daily(key) { return }
        // 壊れたリンクは、離れるかを聞く前に知らせる
        if case .custom(let payload) = link,
           Library.shared.parts.flatMap({ CustomCase(payload: payload, parts: $0) }) == nil {
            router.showSettings = false
            router.showPurchase = false
            router.brokenLink = true
            return
        }
        if let top = router.path.last, top == router.confirmRoute {
            router.pendingLink = url
            return
        }
        router.showSettings = false
        router.showPurchase = false
        switch link {
        case .today, .number:
            if let key = dailyKey(link) { openDaily(key) }
        case .custom(let payload):
            router.path = [.custom(payload)]
        }
    }

    private func dailyKey(_ link: DeepLink) -> String? {
        let today = DateKey.today()
        switch link {
        case .today: return today
        // 未来の番号は今日の事件へ
        case .number(let n): return n >= DateKey.number(today) ? today : DateKey.key(fromDays: DateKey.days(DateKey.epoch) + n - 1)
        case .custom: return nil
        }
    }

    private func openDaily(_ key: String) {
        router.path = [ProgressStore.dailyResult(ctx, dateKey: key) == nil ? .daily(key) : .dailyRecord(key)]
    }

    // MARK: 初回起動

    /// 記録が無い人は、最初の 1 回だけ 1-1 を直接開く
    private func firstLaunch() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: SettingsKey.didFirstLaunch) else { return }
        defaults.set(true, forKey: SettingsKey.didFirstLaunch)
        if router.path.isEmpty, DebugFlags.screen == nil, ProgressStore.isEmpty(ctx) {
            router.path = [.chapter("1-1")]
        }
    }

    /// DEBUG：`-UITestScreen` で画面を直接開く
    private func openDebugScreen() {
        guard let spec = DebugFlags.screen, router.path.isEmpty else { return }
        let parts = spec.split(separator: ":", maxSplits: 1).map(String.init)
        let arg = parts.count > 1 ? parts[1] : ""
        switch parts.first {
        case "case": router.path = [.chapter(arg)]
        case "daily": router.path = [.daily(arg)]
        case "record": router.path = [.dailyRecord(arg)]
        case "custom": router.path = [.custom(arg)]
        case "archive": router.path = [.archive]
        case "maker": router.path = [.maker]
        case "purchase": router.showPurchase = true
        case "settings": router.showSettings = true
        default: break
        }
    }
}
