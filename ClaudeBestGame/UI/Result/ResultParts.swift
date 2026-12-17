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
                AvatarView(name: speaker?.name ?? "?", size: 32)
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
                AvatarView(name: culprit?.name ?? "?", size: 72)
                Text(culprit?.name ?? "").scaledFont(22).foregroundStyle(Color.ink)
                Text(culprit?.role ?? "").font(.system(.footnote)).foregroundStyle(Color.ink2)
            }
            if let (a, b) = pair {
                VStack(alignment: .leading, spacing: 10) {
                    Text("決め手").scaledFont(14).foregroundStyle(Color.shu)
                    QuoteRow(item: a, caseFile: caseFile)
                    Image(systemName: "bolt.horizontal.fill").accessibilityHidden(true)
                        .foregroundStyle(Color.shu)
                        .frame(maxWidth: .infinity)
                    QuoteRow(item: b, caseFile: caseFile)
                }
            }
            Text(explanation)
                .font(.system(.subheadline))
                .foregroundStyle(Color.ink)
                .lineSpacing(5)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.sheet))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.rule, lineWidth: 1.5))
    }
}
