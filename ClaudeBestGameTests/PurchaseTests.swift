import XCTest
import StoreKit
import StoreKitTest
@testable import ClaudeBestGame

/// `.storekit` はアプリに入れないので、ソースの場所から読む
@MainActor
final class PurchaseTests: XCTestCase {
    private func makeSession() throws -> SKTestSession {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "WhoIsLying.storekit")
        let session = try SKTestSession(contentsOf: url)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        return session
    }

    private func wait(_ condition: () async -> Bool) async -> Bool {
        for _ in 0..<50 {
            if await condition() { return true }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return false
    }

    func testPurchaseRestoreAndRefund() async throws {
        let session = try makeSession()
        defer { session.clearTransactions() }
        let store = PurchaseStore()
        await store.load()
        XCTAssertEqual(store.product?.id, PurchaseStore.productID)
        XCTAssertEqual(store.loadState, .ready)
        XCTAssertFalse(store.isPurchased)

        await store.purchase()
        XCTAssertTrue(store.isPurchased, store.message ?? "")

        // 別のインスタンス（再起動に相当）も StoreKit から取り直す
        let fresh = PurchaseStore()
        await fresh.refreshEntitlements()
        XCTAssertTrue(fresh.isPurchased)

        let id = try XCTUnwrap(session.allTransactions().first?.identifier)
        try session.refundTransaction(identifier: id)
        let revoked = await wait {
            await store.refreshEntitlements()
            return !store.isPurchased
        }
        XCTAssertTrue(revoked)
    }

    func testPendingPurchase() async throws {
        let session = try makeSession()
        defer { session.clearTransactions() }
        session.askToBuyEnabled = true
        let store = PurchaseStore()
        await store.load()
        await store.purchase()
        XCTAssertTrue(store.isPending)
        XCTAssertFalse(store.isPurchased)

        let id = try XCTUnwrap(session.allTransactions().first?.identifier)
        try session.approveAskToBuyTransaction(identifier: id)
        let approved = await wait {
            await store.refreshEntitlements()
            return store.isPurchased
        }
        XCTAssertTrue(approved)
        XCTAssertFalse(store.isPending)
    }
}
