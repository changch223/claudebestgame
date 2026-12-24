import SwiftUI
import SwiftData
import UserNotifications

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var ctx
    @Environment(\.openURL) private var openURL
    @Environment(PurchaseStore.self) private var purchases
    @AppStorage(SettingsKey.haptics) private var haptics = true
    @AppStorage(SettingsKey.sound) private var sound = true
    @AppStorage(SettingsKey.reminder) private var reminder = false
    @AppStorage(SettingsKey.reminderMinutes) private var reminderMinutes = DailyReminder.defaultMinutes
    @AppStorage(SettingsKey.gameCenter) private var gameCenter = false
    @State private var reminderDenied = false
    @State private var showPurchase = false
    @State private var confirmingReset = false
    @State private var didReset = false

    private var reminderTime: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: reminderMinutes / 60, minute: reminderMinutes % 60, second: 0, of: .now) ?? .now
        } set: {
            let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
            reminderMinutes = (c.hour ?? 8) * 60 + (c.minute ?? 0)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("効果音", isOn: $sound)
                        .tint(Color.shu)
                    Toggle("触覚フィードバック", isOn: $haptics)
                        .tint(Color.shu)
                }
                Section {
                    Toggle("朝の通知", isOn: $reminder)
                        .tint(Color.shu)
                    if reminder {
                        DatePicker("時刻", selection: reminderTime, displayedComponents: .hourAndMinute)
                    }
                    if reminderDenied {
                        Text("通知が許可されていないため、オンにできません。端末の「設定」で通知を許可してください。")
                            .font(.footnote)
                            .foregroundStyle(Color.warn)
                        Button("端末の設定を開く") {
                            if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                        }
                    }
                }
                Section {
                    Toggle("Game Center", isOn: $gameCenter)
                        .tint(Color.shu)
                } footer: {
                    Text("オンにすると、実績が Game Center に記録されます。")
                }
                Section {
                    if purchases.isPurchased {
                        Label("全事件を解放済み", systemImage: "checkmark.seal.fill")
                    } else {
                        Button("事件簿 全章") { showPurchase = true }
                    }
                    Button("購入を復元") { Task { await purchases.restore() } }
                        .disabled(purchases.isWorking)
                    if let message = purchases.message {
                        Text(verbatim: message).font(.footnote).foregroundStyle(Color.ink2)
                    }
                }
                Section {
                    Link("プライバシー", destination: PurchaseView.privacyURL)
                    Link("利用規約", destination: PurchaseView.termsURL)
                }
                Section {
                    if confirmingReset {
                        Text("解決の記録・ベストタイム・連続日数がすべて消えます。元に戻せません。")
                            .font(.footnote)
                            .foregroundStyle(Color.ink2)
                        Button("記録をリセットする", role: .destructive) {
                            ProgressStore.resetAll(ctx)
                            confirmingReset = false
                            didReset = true
                        }
                        Button("やめる") { confirmingReset = false }
                    } else {
                        Button("記録のリセット", role: .destructive) { confirmingReset = true }
                    }
                    if didReset {
                        Text("リセットしました").font(.footnote).foregroundStyle(Color.ink2)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.paper)
            .navigationTitle("設定")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完了") { dismiss() }
                }
            }
        }
        .sheet(isPresented: $showPurchase) { PurchaseView() }
        .onChange(of: reminder) { _, on in
            guard on else { DailyReminder.disable(); return }
            reminderDenied = false
            Task {
                if await !DailyReminder.enable(minutes: reminderMinutes) {
                    reminder = false
                    reminderDenied = true
                }
            }
        }
        .onChange(of: reminderMinutes) { _, minutes in
            if reminder { Task { await DailyReminder.schedule(minutes: minutes) } }
        }
        .onChange(of: gameCenter) { _, on in
            if on {
                GameCenterService.shared.authenticate()
                GameCenterService.shared.report(ProgressStore.achievements(ctx))
            }
        }
        .task {
            // 端末の設定で取り消されていたら、トグルを戻す
            let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
            if reminder, status == .denied {
                reminder = false
                reminderDenied = true
            }
        }
    }
}
