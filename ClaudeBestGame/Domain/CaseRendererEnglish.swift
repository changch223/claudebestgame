import Foundation

/// 英語の描画（話者の一人称。口調は 1 種）。人名に敬称は付けない。
nonisolated extension CaseRenderer {
    func renderEnglish(_ logic: DailyLogic) -> CaseFile {
        let theme = EnglishTheme.all[logic.themeIndex]
        var file = logic.skeleton()
        file.title = theme.loot
        file.intro = "\(theme.intro) There were \(logic.personCount) people at the scene."
        file.slots = Array(theme.slots.prefix(logic.slotCount))
        file.persons = (0..<logic.personCount).map {
            Person(id: DailyLogic.personIDs[$0], name: EnglishTheme.namePool[logic.nameIdx[$0]], role: theme.roles[logic.roleIdx[$0]])
        }
        let places = logic.placeIdx.map { theme.places[$0] }
        file.places = places.enumerated().map { Place(id: logic.placeID($0.offset), name: $0.element.name) }
        let names = file.persons.map(\.name)

        func text(_ p: Phrase, repeatsSlot: Bool) -> String {
            let slot = file.slots[p.slot]
            let multi = logic.slotCount > 1
            let place = p.place.map { places[$0] }
            let other = p.other.map { names[$0] } ?? ""
            switch p.kind {
            case .atSelf: return "\(slot), I was \(place?.at ?? "")."
            case .together:
                if multi && !repeatsSlot { return "\(slot), I was with \(other)." }
                return "I was with \(other) the whole time."
            case .alone:
                if multi && !repeatsSlot { return "\(slot), I didn't see anyone." }
                return "I didn't see anyone."
            case .saw: return "\(slot), I saw \(other) \(place?.at ?? "")."
            case .notAt:
                if multi { return "\(slot), \(other) didn't come to \(place?.the ?? "")." }
                return "\(other) never came to \(place?.the ?? "")."
            }
        }

        for (i, spec) in logic.specs.enumerated() {
            if let clue = spec.clue {
                switch clue {
                case .count(let place, let slot, let n):
                    let pl = places[place]
                    file.items[i].label = pl.name.prefix(1).uppercased() + pl.name.dropFirst() + " " + EnglishObject.lowerFirst(pl.object.label)
                    file.items[i].text = pl.object.countText(n: n, at: pl.at, slot: file.slots[slot])
                case .zero(let place, let slot):
                    file.items[i].label = "Security camera"
                    file.items[i].text = "Nobody \(places[place].at), \(EnglishObject.lowerFirst(file.slots[slot]))."
                case .log(let person, let place, let slot):
                    file.items[i].label = "Key card log"
                    file.items[i].text = "\(names[person])'s card was used at \(places[place].the), \(EnglishObject.lowerFirst(file.slots[slot]))."
                }
            } else {
                file.items[i].text = spec.phrases.enumerated().map { j, ph in
                    text(ph, repeatsSlot: j > 0 && spec.phrases[j - 1].slot == ph.slot)
                }.joined(separator: " ")
            }
        }
        // スロットの終わりが "p.m." のとき、文末のピリオドが二重にならないようにする
        for i in file.items.indices where file.items[i].text.hasSuffix("..") { file.items[i].text.removeLast() }
        file.explanation = explanation(for: file)
        return file
    }

    func englishExplanation(_ file: CaseFile, liar: Item, other: Item) -> String {
        let c = file.person(file.culprit)?.name ?? ""
        if file.isCulpritStatement(other) {
            return "\(c) said, \"\(liar.text)\" but also said, \"\(other.text)\" \(c) was lying."
        }
        if other.kind == .clue {
            return "\(c) said, \"\(liar.text)\" But the evidence shows: \(other.label ?? "evidence") — \(other.text) \(c) was lying."
        }
        let w = file.person(other.speaker)?.name ?? ""
        var reason = "The two accounts can't both be true."
        if let s = support(file, liar: liar, other: other) {
            reason += " \(s) fits \(w)'s version."
        } else {
            reason += " \(w)'s story is the one that fits the rest of the evidence."
        }
        return "\(c) said, \"\(liar.text)\" But \(w) said, \"\(other.text)\" \(reason) \(c) was lying."
    }
}
