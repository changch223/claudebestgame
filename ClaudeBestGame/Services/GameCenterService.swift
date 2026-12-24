import Foundation
import GameKit
import UIKit
import os

/// Game Center は設定で ON にした人だけ。認証や送信に失敗しても、ほかの動作には影響しない。
@MainActor
final class GameCenterService {
    static let shared = GameCenterService()
    private nonisolated static let logger = Logger(subsystem: "CHIA.ClaudeBestGame", category: "GameCenter")

    enum Achievement: String, CaseIterable {
        case firstSolve = "first_solve"
        case streak7 = "streak_7"
        case streak30 = "streak_30"
        case casebookComplete = "casebook_complete"
    }

    private var started = false
    /// 送れていない実績。連続日数は後で切れることがあるので、送れるまで端末に残す
    private var pending: Set<Achievement> {
        get { Set((UserDefaults.standard.stringArray(forKey: "gameCenterPending") ?? []).compactMap(Achievement.init)) }
        set { UserDefaults.standard.set(newValue.map(\.rawValue).sorted(), forKey: "gameCenterPending") }
    }

    private init() {}

    static func earned(totalSolved: Int, streak: Int, solvedCases: Set<String>, allCases: Set<String>) -> Set<Achievement> {
        var out: Set<Achievement> = []
        if totalSolved >= 1 { out.insert(.firstSolve) }
        if streak >= 7 { out.insert(.streak7) }
        if streak >= 30 { out.insert(.streak30) }
        if !allCases.isEmpty, allCases.isSubset(of: solvedCases) { out.insert(.casebookComplete) }
        return out
    }

    var enabled: Bool { UserDefaults.standard.bool(forKey: SettingsKey.gameCenter) }

    func authenticate() {
        guard enabled, !started else { return }
        started = true
        GKLocalPlayer.local.authenticateHandler = { controller, error in
            Task { @MainActor in
                if let controller {
                    Self.topController()?.present(controller, animated: true)
                } else if let error {
                    Self.logger.info("認証できません: \(String(describing: error))")
                } else {
                    GameCenterService.shared.flush()
                }
            }
        }
    }

    func report(_ achievements: Set<Achievement>) {
        guard enabled else { return }
        pending.formUnion(achievements)
        flush()
    }

    private func flush() {
        guard enabled, GKLocalPlayer.local.isAuthenticated, !pending.isEmpty else { return }
        let sending = pending
        let list = sending.map { a in
            let g = GKAchievement(identifier: a.rawValue)
            g.percentComplete = 100
            g.showsCompletionBanner = true
            return g
        }
        GKAchievement.report(list) { error in
            if let error {
                Self.logger.info("実績を送れません: \(String(describing: error))")
            } else {
                Task { @MainActor in GameCenterService.shared.pending.subtract(sending) }
            }
        }
    }

    private static func topController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        var top = scene?.keyWindow?.rootViewController
        while let next = top?.presentedViewController { top = next }
        return top
    }
}
