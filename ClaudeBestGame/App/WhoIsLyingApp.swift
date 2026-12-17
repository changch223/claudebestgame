import SwiftUI
import SwiftData

enum Route: Hashable {
    case chapter(String)   // case id
    case daily(String)     // dateKey
    case dailyRecord(String) // 記録済みの今日の結果
}

@Observable
final class Router {
    var path: [Route] = []
}

/// 同梱コンテンツ（第1章）
@MainActor
final class Library {
    static let shared = Library()
    let chapter1: Chapter?
    private init() { chapter1 = CaseLoader.loadChapter1() }
    var chapter1Cases: [CaseFile] { chapter1?.cases ?? [] }
}

@main
struct WhoIsLyingApp: App {
    private let container = ProgressStore.makeContainer()
    @State private var router = Router()

    init() {
        UserDefaults.standard.register(defaults: [SettingsKey.haptics: true])
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(router)
                .environment(\.locale, AppLanguage.locale)
                .modelContainer(container)
        }
    }
}

struct RootView: View {
    @Environment(Router.self) private var router

    var body: some View {
        @Bindable var router = router
        NavigationStack(path: $router.path) {
            HomeView()
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .dailyRecord(let key):
                        DailyRecordView(dateKey: key)
                            .toolbar(.hidden, for: .navigationBar)
                    default:
                        CaseScreen(route: route)
                            .id(route)
                            .toolbar(.hidden, for: .navigationBar)
                    }
                }
        }
        .tint(Color.shu)
    }
}
