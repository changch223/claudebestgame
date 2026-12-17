import Foundation

/// 事件の文章の言語。日本語以外の端末はすべて英語。
nonisolated enum CaseLanguage: String, Sendable {
    case ja, en
}

/// 言語非依存の DailyLogic から、人物名・場所名・証言・証拠・解説の文章を作る。乱数は使わない。
nonisolated struct CaseRenderer: Sendable {
    var language: CaseLanguage = .ja

    func render(_ logic: DailyLogic) -> CaseFile {
        if language == .en { return renderEnglish(logic) }
        let theme = ThemePack.all[logic.themeIndex]
        var file = logic.skeleton()
        file.title = theme.loot
        file.intro = "\(theme.intro)現場にいたのは\(logic.personCount)人。"
        file.slots = Array(theme.slots.prefix(logic.slotCount))
        file.persons = (0..<logic.personCount).map {
            Person(id: DailyLogic.personIDs[$0], name: ThemePack.namePool[logic.nameIdx[$0]], role: theme.roles[logic.roleIdx[$0]])
        }
        file.places = logic.placeIdx.enumerated().map { Place(id: logic.placeID($0.offset), name: theme.places[$0.element].name) }

        let ctx = Context(logic: logic, theme: theme, slots: file.slots, names: file.persons.map(\.name),
                          placeNames: file.places.map(\.name))
        for (i, spec) in logic.specs.enumerated() {
            if let clue = spec.clue {
                let (label, text) = ctx.clueText(clue)
                file.items[i].label = label
                file.items[i].text = text
            } else if let speaker = spec.speaker {
                file.items[i].text = spec.phrases.enumerated().map { j, ph in
                    // 同じ証言の中で直前の文と同じ時間帯なら、時間帯ラベルを繰り返さない
                    ctx.text(ph, tone: logic.tones[speaker], repeatsSlot: j > 0 && spec.phrases[j - 1].slot == ph.slot)
                }.joined()
            }
        }
        file.explanation = explanation(for: file)
        return file
    }

    // MARK: - 文

    private struct Context {
        let logic: DailyLogic
        let theme: ThemePack
        let slots: [String]
        let names: [String]
        let placeNames: [String]

        var multi: Bool { logic.slotCount > 1 }

        func text(_ p: Phrase, tone: Tone, repeatsSlot: Bool = false) -> String {
            let multi = self.multi && !repeatsSlot
            let slot = slots[p.slot]
            let place = p.place.map { placeNames[$0] } ?? ""
            let other = p.other.map { names[$0] } ?? ""
            switch (p.kind, tone) {
            case (.atSelf, .polite): return "\(slot)は\(place)にいました。"
            case (.atSelf, .casual): return "\(slot)は\(place)にいたよ。"
            case (.atSelf, .butler): return "\(slot)は\(place)におりました。"
            case (.atSelf, .youth): return "\(slot)は\(place)にいたっす。"

            case (.together, .polite): return multi ? "\(slot)は\(other)さんと一緒でした。" : "\(other)さんとずっと一緒でした。"
            case (.together, .casual): return multi ? "\(slot)は\(other)さんと一緒だったよ。" : "\(other)さんとずっと一緒だったよ。"
            case (.together, .butler): return multi ? "\(slot)は\(other)さんとご一緒しておりました。" : "\(other)さんとずっとご一緒しておりました。"
            case (.together, .youth): return multi ? "\(slot)は\(other)さんと一緒だったっす。" : "\(other)さんとずっと一緒だったっす。"

            case (.alone, .polite): return multi ? "\(slot)は誰にも会っていません。" : "誰にも会っていません。"
            case (.alone, .casual): return multi ? "\(slot)は誰にも会ってないよ。" : "誰にも会ってないよ。"
            case (.alone, .butler): return multi ? "\(slot)はどなたにもお会いしておりません。" : "どなたにもお会いしておりません。"
            case (.alone, .youth): return multi ? "\(slot)は誰とも会ってないっす。" : "誰とも会ってないっす。"

            case (.saw, .polite): return "\(slot)、\(place)で\(other)さんを見かけました。"
            case (.saw, .casual): return "\(slot)、\(place)で\(other)さんを見かけたよ。"
            case (.saw, .butler): return "\(slot)、\(place)で\(other)さんをお見かけしました。"
            case (.saw, .youth): return "\(slot)、\(place)で\(other)さんを見たっす。"

            case (.notAt, .polite): return (multi ? "\(slot)、" : "") + "\(other)さんは\(place)には来ていません。"
            case (.notAt, .casual): return (multi ? "\(slot)、" : "") + "\(other)さんは\(place)には来てないよ。"
            case (.notAt, .butler): return (multi ? "\(slot)、" : "") + "\(other)さんは\(place)にはお見えになっておりません。"
            case (.notAt, .youth): return (multi ? "\(slot)、" : "") + "\(other)さんは\(place)には来てないっす。"
            }
        }

        func clueText(_ c: ClueSpec) -> (label: String, text: String) {
            switch c {
            case .count(let place, let slot, let n):
                let tp = theme.places[logic.placeIdx[place]]
                return ("\(placeNames[place])の\(tp.object)", tp.countText(slot: slots[slot], n: n))
            case .zero(let place, let slot):
                return ("防犯カメラ", "\(slots[slot])の\(placeNames[place])には誰も映っていない")
            case .log(let person, let place, let slot):
                return ("入退室ログ", "\(slots[slot])、\(names[person])のカードが\(placeNames[place])で使われている")
            }
        }
    }

    // MARK: - 解説

    func explanation(for file: CaseFile) -> String {
        guard let (a, b) = DailyGenerator.bestProof(file) else { return "" }
        let (liar, other) = file.isCulpritStatement(a) ? (a, b) : (b, a)
        return explanation(file, liar: liar, other: other)
    }

    /// 犯人の証言と衝突し、相手（other）の証言とは矛盾しない証拠か第三者の証言を 1 つ挙げる
    func support(_ file: CaseFile, liar: Item, other: Item) -> String? {
        let solver = Solver(file)
        let usable = file.items.filter { $0.id != liar.id && $0.id != other.id && !solver.pairConflicts($0, other) }
        // 他者の証言は犯人本人・相手本人を除く（伏せも含める）
        func thirdParty(_ e: Item) -> Bool { e.kind == .statement && e.speaker != file.culprit && e.speaker != other.speaker }
        // 相手（W）の証言と同じ人物・場所・時間帯を扱っているか
        func related(_ e: Item) -> Bool {
            e.claims.contains { c in
                other.claims.contains { o in
                    c.slot == o.slot && (
                        [c.person, c.other].compactMap { $0 }.contains { p in [o.person, o.other].compactMap { $0 }.contains(p) }
                        || (c.place != nil && c.place == o.place))
                }
            }
        }
        let tiers: [(Item) -> Bool] = [
            { $0.kind == .clue && solver.pairConflicts($0, liar) },     // 犯人の証言と矛盾する証拠
            { thirdParty($0) && solver.pairConflicts($0, liar) },       // 犯人の証言と矛盾する第三者の証言（伏せも含む）
            { $0.kind == .clue && related($0) },                         // W の証言と同じ事実を扱う証拠
            { thirdParty($0) && related($0) },                           // W の証言と同じ事実を扱う第三者の証言
        ]
        for tier in tiers {
            guard let e = usable.first(where: tier) else { continue }
            if e.kind == .clue {
                return language == .en ? "The \"\(e.label ?? "evidence")\" clue" : "「\(e.label ?? "証拠")」"
            }
            let name = file.person(e.speaker)?.name ?? ""
            return language == .en ? "\(name)'s statement" : "\(name)の証言"
        }
        return nil
    }

    func explanation(_ file: CaseFile, liar: Item, other: Item) -> String {
        if language == .en { return englishExplanation(file, liar: liar, other: other) }
        let culpritName = file.person(file.culprit)?.name ?? ""
        if file.isCulpritStatement(other) {
            return "\(culpritName)は『\(liar.text)』と言ったが、一方で『\(other.text)』とも言っている。嘘をついたのは\(culpritName)。"
        }
        let detail: String
        if other.kind == .clue {
            detail = "「\(other.label ?? "証拠")」に『\(other.text)』とあった"
        } else {
            let who = file.person(other.speaker)?.name ?? ""
            detail = "\(who)が『\(other.text)』と証言している"
            let reason: String
            if let s = support(file, liar: liar, other: other) {
                reason = "\(s)と合うのは\(who)の方だ。"
            } else {
                reason = "ほかの証言や証拠と合うのは\(who)の方だ。"
            }
            return "\(culpritName)は『\(liar.text)』と証言したが、\(detail)。2人の話は両立しない。\(reason)嘘をついたのは\(culpritName)。"
        }
        return "\(culpritName)は『\(liar.text)』と証言したが、\(detail)。嘘をついたのは\(culpritName)。"
    }
}
