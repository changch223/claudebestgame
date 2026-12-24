import Foundation

/// 本編の解放条件。ホーム・結果画面・次の事件で同じものを使う
nonisolated enum Unlock: Equatable, Sendable {
    case open
    case needsPrevious
    case needsPurchase

    /// - position: 章の中で何件目か（0 始まり）
    static func state(chapter: Int, position: Int, previousSolved: Bool, purchased: Bool) -> Unlock {
        if position == 0 { return .open }
        if chapter > 1, !purchased { return .needsPurchase }
        return previousSolved ? .open : .needsPrevious
    }
}
