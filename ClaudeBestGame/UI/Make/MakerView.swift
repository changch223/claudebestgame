import SwiftUI

/// 事件を作って送る。決めるのは場面（消えたもの）・3 人の名前・嘘つきだけ
struct MakerView: View {
    @Environment(Router.self) private var router
    @State private var scene = 0
    @State private var pattern = 0
    @State private var liar = 0
    @State private var names = ["", "", ""]
    @State private var saved: [String] = []
    @State private var started = false

    private var parts: CustomParts? { Library.shared.parts }
    private var language: CaseLanguage { AppLanguage.current }

    private var made: CustomCase? {
        guard Self.nameProblem(names) == nil else { return nil }
        return CustomName.validSet(names).map { CustomCase(scene: scene, pattern: pattern, liar: liar, names: $0) }
    }

    /// 名前が使えない理由
    static func nameProblem(_ names: [String]) -> String? {
        let cleaned = names.map(CustomName.clean)
        if cleaned.contains(where: { $0.count > CustomName.maxLength }) { return AppLanguage.tr("名前は8文字までです") }
        if cleaned.contains(where: { !$0.isEmpty && CustomName.valid($0) == nil }) { return AppLanguage.tr("名前に : / . < > @ は使えません") }
        let filled = cleaned.filter { !$0.isEmpty }
        if filled.contains(where: { !CustomName.isVisible($0) }) { return AppLanguage.tr("見えない文字だけの名前は使えません") }
        if Set(filled).count != filled.count { return AppLanguage.tr("同じ名前は使えません") }
        if filled.count < 3 { return AppLanguage.tr("3人の名前を入れてください") }
        // 8 文字でも結合文字を重ねると長くなり、受け取り側で開けないリンクになる（場面と型は 2 桁で見積もる）
        if let valid = CustomName.validSet(names),
           CustomCase(scene: 99, pattern: 99, liar: 0, names: valid).payload.utf8.count > CustomCase.maxPayloadBytes {
            return AppLanguage.tr("名前に使っている文字が多すぎます")
        }
        return nil
    }

    var body: some View {
        ZStack {
            Color.paper.ignoresSafeArea()
            ScrollView {
                if let parts {
                    VStack(alignment: .leading, spacing: 20) {
                        form(parts)
                        if let made { preview(made, parts) }
                        actions(parts)
                        if !saved.isEmpty { list(parts) }
                    }
                    .padding(20)
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .navigationTitle("事件を作る")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            saved = CustomStore.all()
            #if DEBUG
            // `-UITestScreen maker:名前,名前,名前` で入力済みにする
            if let spec = DebugFlags.screen, spec.hasPrefix("maker:") {
                let given = spec.dropFirst(6).split(separator: ",").map(String.init)
                if given.count == 3 { names = given }
            }
            #endif
            guard !started, let parts else { return }
            started = true
            pattern = Int.random(in: 0..<parts.patterns.count)
        }
    }

    private func heading(_ text: LocalizedStringKey) -> some View {
        Text(text).font(.system(.footnote, weight: .black)).foregroundStyle(Color.ink2)
    }

    private func form(_ parts: CustomParts) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            heading("消えたもの")
            Picker("消えたもの", selection: $scene) {
                ForEach(parts.scenes.indices, id: \.self) { i in
                    Text(verbatim: parts.scenes[i].title(language)).tag(i)
                }
            }
            .pickerStyle(.menu)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.sheet))
            heading("3人の名前（8文字まで）")
            ForEach(0..<3, id: \.self) { i in
                TextField(AppLanguage.tr("名前%lld", i + 1), text: $names[i])
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
            }
            heading("嘘つき（犯人）")
            Picker("嘘つき（犯人）", selection: $liar) {
                ForEach(0..<3, id: \.self) { i in
                    let name = CustomName.clean(names[i])
                    Text(verbatim: name.isEmpty ? AppLanguage.tr("名前%lld", i + 1) : name).tag(i)
                }
            }
            .pickerStyle(.segmented)
        }
    }

    private func preview(_ made: CustomCase, _ parts: CustomParts) -> some View {
        let c = made.caseFile(parts: parts, language: language)
        return VStack(alignment: .leading, spacing: 10) {
            Text(c.intro).font(.system(.subheadline)).foregroundStyle(Color.ink)
            ForEach(c.items) { item in
                QuoteRow(item: item, caseFile: c)
            }
            Button {
                pattern = (pattern + 1) % parts.patterns.count
            } label: {
                Label("別の証言にする", systemImage: "arrow.triangle.2.circlepath")
                    .font(.system(.subheadline, weight: .bold))
                    .foregroundStyle(Color.shu)
            }
            .padding(.top, 4)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.sheet))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.rule, lineWidth: 1.5))
    }

    @ViewBuilder
    private func actions(_ parts: CustomParts) -> some View {
        if let made {
            VStack(spacing: 10) {
                ShareButton(
                    text: {
                        // 送る瞬間に一覧へ残す
                        CustomStore.add(made.payload)
                        saved = CustomStore.all()
                        return ShareText.custom(made, title: parts.scenes[made.scene].title(language))
                    },
                    card: {
                        let c = made.caseFile(parts: parts, language: language)
                        return ShareCardView(heading: c.title, tagline: ShareCardView.tagline(for: c),
                                             result: AppLanguage.tr("あなたは見抜ける？"), faces: ShareCardView.silhouettes(c))
                    },
                    label: { Label("送る", systemImage: "paperplane.fill") })
                    .buttonStyle(PrimaryButtonStyle())
                Button("試し解き") {
                    CustomStore.add(made.payload)
                    router.path.append(.custom(made.payload))
                }
                .buttonStyle(PrimaryButtonStyle(filled: false))
            }
        } else if let problem = Self.nameProblem(names) {
            Text(verbatim: problem)
                .font(.system(.footnote, weight: .bold))
                .foregroundStyle(Color.warn)
        }
    }

    private func list(_ parts: CustomParts) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            heading("作った事件")
            ForEach(saved, id: \.self) { payload in
                if let c = CustomCase(payload: payload, parts: parts) {
                    HStack(spacing: 12) {
                        Button {
                            router.path.append(.custom(payload))
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: parts.scenes[c.scene].title(language))
                                    .font(.system(.body, weight: .bold)).foregroundStyle(Color.ink)
                                Text(verbatim: c.names.joined(separator: " / "))
                                    .font(.system(.caption)).foregroundStyle(Color.ink2)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(PressableStyle())
                        Button {
                            CustomStore.remove(payload)
                            saved = CustomStore.all()
                        } label: {
                            Image(systemName: "trash").foregroundStyle(Color.ink2).frame(width: 36, height: 36)
                        }
                        .accessibilityLabel("削除")
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.sheet))
                }
            }
        }
    }
}
