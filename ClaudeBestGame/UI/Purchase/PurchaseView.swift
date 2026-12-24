import SwiftUI
import StoreKit

/// 全事件の買い切り
struct PurchaseView: View {
    static let termsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let privacyURL = URL(string: "https://changch223.github.io/claudebestgame/privacy.html")!

    @Environment(PurchaseStore.self) private var purchases
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("事件簿 全章").scaledFont(28).foregroundStyle(Color.ink)
                    Text("第2〜5章の2件目から6件目まで、20件の事件が解けるようになります。1回だけの購入で、ずっと遊べます。")
                        .font(.system(.body))
                        .foregroundStyle(Color.ink)
                    chapters
                    Text("第1章、毎日の事件、過去の事件、事件づくりは、これからも無料です。")
                        .font(.system(.footnote))
                        .foregroundStyle(Color.ink2)
                    buy
                    Button("購入を復元") { Task { await purchases.restore() } }
                        .buttonStyle(PrimaryButtonStyle(filled: false))
                        .disabled(purchases.isWorking)
                    if let message = purchases.message {
                        Text(verbatim: message).font(.system(.footnote, weight: .bold)).foregroundStyle(Color.warn)
                    }
                    HStack(spacing: 20) {
                        Link("利用規約", destination: Self.termsURL)
                        Link("プライバシー", destination: Self.privacyURL)
                    }
                    .font(.system(.footnote))
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Color.paper)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完了") { dismiss() }
                }
            }
        }
        .task { await purchases.load() }
    }

    private var chapters: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Library.shared.chapters.filter { $0.chapter > 1 }, id: \.chapter) { ch in
                Label {
                    Text(verbatim: Library.shared.title(of: ch))
                } icon: {
                    Image(systemName: "folder.fill").foregroundStyle(Color.shu)
                }
                .font(.system(.body, weight: .bold))
                .foregroundStyle(Color.ink)
            }
        }
    }

    @ViewBuilder
    private var buy: some View {
        if purchases.isPurchased {
            Label("解放済みです。ありがとうございます。", systemImage: "checkmark.seal.fill")
                .font(.system(.body, weight: .bold))
                .foregroundStyle(Color.shu)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Button {
                    Task { await purchases.purchase() }
                } label: {
                    if let product = purchases.product {
                        Text(verbatim: AppLanguage.tr("%@で解放する", product.displayPrice))
                    } else {
                        Text("解放する")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(purchases.product == nil || purchases.isWorking)
                .opacity(purchases.product == nil ? 0.5 : 1)
                if purchases.isPending {
                    Text("承認待ちです。承認されると自動で解放されます。")
                        .font(.system(.footnote)).foregroundStyle(Color.warn)
                }
                switch purchases.loadState {
                case .loading:
                    if purchases.product == nil { ProgressView() }
                case .failed:
                    Text("App Storeから商品の情報を取得できませんでした。通信を確認してください。")
                        .font(.system(.footnote)).foregroundStyle(Color.warn)
                    Button("もう一度読み込む") { Task { await purchases.load() } }
                        .font(.system(.footnote, weight: .bold))
                case .ready:
                    EmptyView()
                }
            }
        }
    }
}
