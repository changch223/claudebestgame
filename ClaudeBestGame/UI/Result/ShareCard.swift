import SwiftUI
import UIKit

/// 共有する画像。嘘つきを明かさない影絵の顔と、番号、結果だけを描く（配色は固定）
struct ShareCardView: View {
    let heading: String
    let tagline: String
    let result: String
    let faces: [FaceSpec]

    /// 影絵は 3〜4 人分
    static func silhouettes(_ c: CaseFile) -> [FaceSpec] {
        var faces = c.faces
        var extra = 0
        while faces.count < 3 {
            extra += 1
            faces.append(FaceSpec(hair: (faces.last?.hair ?? 0) + extra, accessory: 0, skin: 0, top: 0))
        }
        return Array(faces.prefix(4))
    }

    static func tagline(for c: CaseFile) -> String {
        switch c.rule {
        case .single: return AppLanguage.tr("この中に、嘘つきがひとり。")
        case .accomplices: return AppLanguage.tr("この中に、嘘つきがふたり。")
        case .whiteLie where c.liars.count > 2, .mistake where c.liars.count > 2: return AppLanguage.tr("この中に、事実と違う話が3人分。")
        case .whiteLie, .mistake: return AppLanguage.tr("この中に、事実と違う話がふたり分。")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: heading)
                .font(.system(size: 24, weight: .black))
                .lineLimit(2)
                .minimumScaleFactor(0.6)
            Text(verbatim: tagline)
                .font(.system(size: 17, weight: .bold))
            Text(verbatim: result)
                .font(.system(size: 17, weight: .bold))
            HStack(spacing: 6) {
                ForEach(faces.indices, id: \.self) { i in
                    FaceView(spec: faces[i], silhouette: true)
                        .frame(maxWidth: .infinity)
                        .frame(height: 120)
                }
            }
        }
        .foregroundStyle(Color.white)
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .frame(width: 360, alignment: .leading)
        .background(Color(red: 0xC9 / 255, green: 0x28 / 255, blue: 0x1D / 255))
    }

    @MainActor
    func image() -> UIImage? {
        let renderer = ImageRenderer(content: self)
        renderer.scale = 3
        return renderer.uiImage
    }
}

/// テキスト + リンク + 画像カードをまとめて共有する
struct ShareButton<Label: View>: View {
    let text: () -> String
    var card: (() -> ShareCardView)?
    @ViewBuilder let label: () -> Label
    @State private var payload: SharePayload?

    var body: some View {
        Button {
            var items: [Any] = [text()]
            if let image = card?().image() { items.insert(image, at: 0) }
            payload = SharePayload(items: items)
        } label: {
            label()
        }
        .sheet(item: $payload) { p in
            ActivityView(items: p.items)
                .presentationDetents([.medium, .large])
        }
    }
}

private struct SharePayload: Identifiable {
    let id = UUID()
    let items: [Any]
}

private struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

/// デイリーの共有（テキストの組み立てと画像カード）
struct DailyShareButton<Label: View>: View {
    let number: Int
    let solved: Bool
    let seconds: Int
    let asks: Int
    let stars: Int
    let streak: Int
    let caseFile: CaseFile?
    @ViewBuilder let label: () -> Label

    var body: some View {
        ShareButton(
            text: { ShareText.daily(number: number, solved: solved, seconds: seconds, asks: asks, stars: stars, streak: streak) },
            card: caseFile.map { c in
                {
                    ShareCardView(heading: AppLanguage.tr("ウソつきは誰だ？ #%lld", number),
                                  tagline: ShareCardView.tagline(for: c),
                                  result: solved
                                    ? AppLanguage.tr("%@で解決 %@", Scoring.timeString(seconds), String(repeating: "★", count: stars))
                                    : AppLanguage.tr("迷宮入り"),
                                  faces: ShareCardView.silhouettes(c))
                }
            },
            label: label)
    }
}
