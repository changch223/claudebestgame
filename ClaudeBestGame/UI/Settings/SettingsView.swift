import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var ctx
    @AppStorage(SettingsKey.haptics) private var haptics = true
    @State private var confirmingReset = false
    @State private var didReset = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("触覚フィードバック", isOn: $haptics)
                        .tint(Color.shu)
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
    }
}
