import Foundation
import UserNotifications

/// 朝の通知（端末内通知）。設定で ON にした人だけ。
enum DailyReminder {
    static let identifier = "daily-reminder"
    static let defaultMinutes = 8 * 60

    /// 許可を求めて予約する。拒否されたら false
    static func enable(minutes: Int) async -> Bool {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        guard granted else { return false }
        await schedule(minutes: minutes)
        return true
    }

    static func schedule(minutes: Int) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        let content = UNMutableNotificationContent()
        content.title = AppLanguage.tr("ウソつきは誰だ？")
        content.body = AppLanguage.tr("今日の事件が届きました。嘘つきを見抜けますか？")
        content.sound = .default
        var at = DateComponents()
        at.hour = minutes / 60
        at.minute = minutes % 60
        let trigger = UNCalendarNotificationTrigger(dateMatching: at, repeats: true)
        try? await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
    }

    static func disable() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
    }
}
