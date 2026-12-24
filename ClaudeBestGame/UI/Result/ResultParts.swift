import SwiftUI

/// 決め手の引用 1 行（証言または証拠）
struct QuoteRow: View {
    let item: Item
    let caseFile: CaseFile

    var body: some View {
        let isClue = item.kind == .clue
        let speaker = caseFile.person(item.speaker)
        HStack(alignment: .top, spacing: 10) {
            if isClue {
                ClueIconBox(symbol: ClueIconBox.symbol(for: item.label ?? ""), size: 32)
            } else {
                FaceBadge(spec: caseFile.face(item.speaker ?? ""), size: 32)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(isClue ? (item.label ?? AppLanguage.tr("証拠")) : (speaker?.name ?? ""))
                    .font(.system(.caption, weight: .bold))
                    .foregroundStyle(Color.ink2)
                Text(verbatim: AppLanguage.quote(item.text))
                    .font(.system(.subheadline))
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }
}

/// 決め手の 2 つ
private struct ProofQuotes: View {
    let pair: (Item, Item)
    let caseFile: CaseFile

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("決め手").scaledFont(14).foregroundStyle(Color.shu)
            QuoteRow(item: pair.0, caseFile: caseFile)
            Image(systemName: "bolt.horizontal.fill").accessibilityHidden(true)
                .foregroundStyle(Color.shu)
                .frame(maxWidth: .infinity)
            QuoteRow(item: pair.1, caseFile: caseFile)
        }
    }
}

private struct AnswerChrome: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(18)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.sheet))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.rule, lineWidth: 1.5))
    }
}

/// 犯人・決め手の引用・解説をまとめたカード（結果画面と記録画面で共通）
struct AnswerCard: View {
    let caseFile: CaseFile
    let pair: (Item, Item)?
    let explanation: String

    var body: some View {
        let culprit = caseFile.person(caseFile.culprit)
        VStack(spacing: 16) {
            VStack(spacing: 6) {
                Text("犯人").font(.system(.caption, weight: .bold)).foregroundStyle(Color.ink2)
                FaceBadge(spec: caseFile.face(caseFile.culprit), mood: .caught, size: 84)
                Text(culprit?.name ?? "").scaledFont(22).foregroundStyle(Color.ink)
                if let role = culprit?.role, !role.isEmpty {
                    Text(role).font(.system(.footnote)).foregroundStyle(Color.ink2)
                }
            }
            if let pair { ProofQuotes(pair: pair, caseFile: caseFile) }
            Text(explanation)
                .font(.system(.subheadline))
                .foregroundStyle(Color.ink)
                .lineSpacing(5)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .modifier(AnswerChrome())
    }
}

/// 嘘つきが複数いる事件：全員の役割と、それぞれの決め手
struct MultiAnswerCard: View {
    let caseFile: CaseFile
    let proofs: [String: (Item, Item)]

    static func role(of person: String, in c: CaseFile) -> String {
        if person == c.culprit { return AppLanguage.tr("犯人") }
        switch c.rule {
        case .accomplices: return AppLanguage.tr("共犯")
        case .whiteLie: return AppLanguage.tr("かばった人")
        case .mistake: return AppLanguage.tr("勘違いした人")
        case .single: return ""
        }
    }

    var body: some View {
        // 犯人を先に
        let liars = caseFile.persons.filter { caseFile.liars.contains($0.id) }
            .sorted { ($0.id == caseFile.culprit ? 0 : 1) < ($1.id == caseFile.culprit ? 0 : 1) }
        VStack(spacing: 18) {
            ForEach(liars) { p in
                VStack(spacing: 10) {
                    HStack(spacing: 12) {
                        FaceBadge(spec: caseFile.face(p.id), mood: .caught, size: 60)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: Self.role(of: p.id, in: caseFile))
                                .font(.system(.caption, weight: .black))
                                .foregroundStyle(Color.shu)
                            Text(p.name).scaledFont(20).foregroundStyle(Color.ink)
                            if !p.role.isEmpty {
                                Text(p.role).font(.system(.footnote)).foregroundStyle(Color.ink2)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    if let pair = proofs[p.id] { ProofQuotes(pair: pair, caseFile: caseFile) }
                }
                Divider()
            }
            Text(caseFile.explanation)
                .font(.system(.subheadline))
                .foregroundStyle(Color.ink)
                .lineSpacing(5)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .modifier(AnswerChrome())
    }
}
