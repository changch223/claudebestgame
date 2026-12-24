import Foundation
import Observation
import StoreKit

/// 全事件の買い切り（StoreKit 2・非消耗型）。購入済みかどうかは常に StoreKit から取り、端末には保存しない。
@Observable
final class PurchaseStore {
    static let productID = "CHIA.ClaudeBestGame.fullcasebook"

    enum LoadState: Equatable { case loading, ready, failed }

    private(set) var product: Product?
    private(set) var loadState: LoadState = .loading
    private(set) var entitled = false
    /// 承認待ち（ファミリー共有の承認など）
    private(set) var isPending = false
    private(set) var isWorking = false
    private(set) var message: String?
    @ObservationIgnored private var updates: Task<Void, Never>?

    var isPurchased: Bool { entitled || DebugFlags.purchased }

    init() {
        updates = Task { [weak self] in
            for await result in StoreKit.Transaction.updates {
                await self?.handle(result)
            }
        }
    }

    nonisolated deinit {}

    func load() async {
        await refreshEntitlements()
        if product != nil { return }
        loadState = .loading
        let products = (try? await Product.products(for: [Self.productID])) ?? []
        product = products.first
        loadState = product == nil ? .failed : .ready
    }

    func refreshEntitlements() async {
        var owned = false
        for await result in StoreKit.Transaction.currentEntitlements {
            if case .verified(let t) = result, t.productID == Self.productID, t.revocationDate == nil { owned = true }
        }
        entitled = owned
        if owned { isPending = false }
    }

    func purchase() async {
        guard let product, !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        message = nil
        do {
            switch try await product.purchase() {
            case .success(let result):
                await handle(result)
            case .pending:
                isPending = true
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            message = AppLanguage.tr("購入できませんでした。通信を確認して、もう一度お試しください。")
        }
    }

    func restore() async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        message = nil
        do {
            try await AppStore.sync()
            isPending = false
        } catch {
            message = AppLanguage.tr("復元できませんでした。通信を確認して、もう一度お試しください。")
            return
        }
        await refreshEntitlements()
        message = AppLanguage.tr(entitled ? "購入を復元しました" : "復元できる購入はありませんでした")
    }

    private func handle(_ result: VerificationResult<StoreKit.Transaction>) async {
        guard case .verified(let t) = result else {
            message = AppLanguage.tr("購入を確認できませんでした。「購入を復元」をお試しください。")
            return
        }
        await t.finish()
        // 取り消し（返金）もここに届く。currentEntitlements から外れる
        await refreshEntitlements()
    }
}
