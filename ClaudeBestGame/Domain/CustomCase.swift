import Foundation

/// 「事件を作って送る」の部品（custom.json。アプリと Web で同じファイル）
nonisolated struct CustomParts: Decodable, Sendable {
    struct Text: Decodable, Sendable {
        var ja: String
        var en: String
        func callAsFunction(_ language: CaseLanguage) -> String { language == .ja ? ja : en }
    }
    struct Scene: Decodable, Sendable {
        var title: Text
        var intro: Text
        var slot: Text
        var places: [Text]
    }
    struct Entry: Decodable, Sendable {
        var id: String
        var by: String?       // "L" 嘘つき / "X" "Y" 正直者 / null 証拠
        var hidden: Bool
        var text: Text
        var claims: [Claim]   // person / other は L X Y、place は P0〜P3
    }
    struct Pattern: Decodable, Sendable {
        var minAsks: Int
        var conflicts: [[String]]
        var items: [Entry]
    }
    var version: Int
    var clueLabel: Text
    var scenes: [Scene]
    var patterns: [Pattern]
}

/// 名前の規則。作成時とリンクの復号時で同じものを使う
nonisolated enum CustomName {
    static let maxLength = 8
    private static let forbidden = Set<Character>(":/.<>@")

    /// NFC にして、制御文字・改行（と表示順を入れ替える文字）を除き、前後の空白を除く
    static func clean(_ raw: String) -> String {
        let scalars = raw.precomposedStringWithCanonicalMapping.unicodeScalars.filter { u in
            switch u.value {
            case 0x2028, 0x2029, 0x202A...0x202E, 0x2066...0x2069: return false
            default: return u.properties.generalCategory != .control
            }
        }
        return String(String.UnicodeScalarView(scalars)).trimmingCharacters(in: .whitespaces)
    }

    /// 画面に何か見える文字があるか（空白・ゼロ幅・点字の空白・結合文字だけの名前を作らせない）。
    /// 作る画面だけで使う。リンクの復号規則は変えない
    static func isVisible(_ name: String) -> Bool {
        name.unicodeScalars.contains { u in
            if u.properties.isWhitespace || u.properties.isDefaultIgnorableCodePoint || u.value == 0x2800 { return false }
            switch u.properties.generalCategory {
            case .control, .format, .spaceSeparator, .nonspacingMark, .enclosingMark, .unassigned: return false
            default: return true
            }
        }
    }

    /// 使える名前なら整えた形、使えなければ nil
    static func valid(_ raw: String) -> String? {
        let s = clean(raw)
        guard !s.isEmpty, s.count <= maxLength, !s.contains(where: forbidden.contains) else { return nil }
        return s
    }

    /// 3 人分すべて使えて重複がなければ整えた形
    static func validSet(_ raw: [String]) -> [String]? {
        let names = raw.compactMap(valid)
        guard raw.count == 3, names.count == 3, Set(names).count == 3 else { return nil }
        return names
    }
}

/// 作った事件。場面・型・嘘つき・名前だけで決まる（自由な文章は持たない）
nonisolated struct CustomCase: Hashable, Sendable {
    static let version = 1
    static let siteURL = "https://changch223.github.io/claudebestgame/"
    static let maxPayloadBytes = 2048

    var scene: Int
    var pattern: Int
    var liar: Int          // 0〜2（名前の入力順）
    var names: [String]

    private struct Wire: Codable {
        var v: Int
        var s: Int
        var p: Int
        var l: Int
        var n: [String]
    }

    // MARK: リンク

    /// base64url（パディングなし）の JSON
    var payload: String {
        let e = JSONEncoder()
        e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let data = (try? e.encode(Wire(v: Self.version, s: scene, p: pattern, l: liar, n: names))) ?? Data()
        return data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    var link: String { Self.siteURL + "#c=" + payload }

    init(scene: Int, pattern: Int, liar: Int, names: [String]) {
        self.scene = scene
        self.pattern = pattern
        self.liar = liar
        self.names = names
    }

    /// 壊れた入力・範囲外・大きすぎる入力は nil
    init?(payload: String, parts: CustomParts) {
        guard !payload.isEmpty, payload.utf8.count <= Self.maxPayloadBytes,
              payload.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }) else { return nil }
        var b64 = payload.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        b64 += String(repeating: "=", count: (4 - b64.count % 4) % 4)
        guard let data = Data(base64Encoded: b64), let w = try? JSONDecoder().decode(Wire.self, from: data),
              w.v == Self.version, parts.scenes.indices.contains(w.s), parts.patterns.indices.contains(w.p),
              (0..<3).contains(w.l), let names = CustomName.validSet(w.n) else { return nil }
        self.init(scene: w.s, pattern: w.p, liar: w.l, names: names)
    }

    // MARK: 事件

    static let personIDs = ["A", "B", "C"]

    /// 人物と証言は名前の入力順に並べる（型の順のままだと嘘つきがいつも先頭になる）
    func caseFile(parts: CustomParts, language: CaseLanguage) -> CaseFile {
        let sc = parts.scenes[scene], pt = parts.patterns[pattern]
        let honest = [0, 1, 2].filter { $0 != liar }
        let index = ["L": liar, "X": honest[0], "Y": honest[1]]
        let ids = index.mapValues { Self.personIDs[$0] }
        let places = sc.places.enumerated().map { Place(id: "P\($0.offset)", name: $0.element(language)) }

        var values = ["t": sc.slot(language)]
        for (role, i) in index { values[role] = names[i] }
        for (i, p) in places.enumerated() { values["\(i)"] = p.name }

        var items: [Item] = pt.items.map { e in
            let claims = e.claims.map { c in
                var c = c
                c.person = c.person.map { ids[$0] ?? $0 }
                c.other = c.other.map { ids[$0] ?? $0 }
                return c
            }
            return Item(id: e.id, kind: e.by == nil ? .clue : .statement, speaker: e.by.flatMap { ids[$0] },
                        label: e.by == nil ? parts.clueLabel(language) : nil,
                        text: Self.fill(e.text(language), values), hidden: e.hidden, claims: claims)
        }
        // 証言は話す人の順、証拠は最後（同じ人の中では型の順）
        items = items.enumerated()
            .sorted { ($0.element.speaker ?? "~", $0.offset) < ($1.element.speaker ?? "~", $1.offset) }
            .map(\.element)

        return CaseFile(id: "custom", index: 0, title: sc.title(language), intro: sc.intro(language),
                        slots: [sc.slot(language)], places: places,
                        persons: names.enumerated().map { Person(id: Self.personIDs[$0.offset], name: $0.element, role: "") },
                        items: items, culprit: Self.personIDs[liar], explanation: "")
    }

    /// 差し込みは 1 回の走査で行う（名前に {X} などが含まれても再置換しない）
    static func fill(_ template: String, _ values: [String: String]) -> String {
        var out = ""
        var rest = Substring(template)
        while let open = rest.firstIndex(of: "{") {
            out += rest[..<open]
            guard let close = rest[open...].firstIndex(of: "}") else { rest = rest[open...]; break }
            let key = String(rest[rest.index(after: open)..<close])
            out += values[key] ?? String(rest[open...close])
            rest = rest[rest.index(after: close)...]
        }
        return out + rest
    }
}

nonisolated extension CustomParts {
    static func decode(_ data: Data) -> CustomParts? { try? JSONDecoder().decode(CustomParts.self, from: data) }
}
