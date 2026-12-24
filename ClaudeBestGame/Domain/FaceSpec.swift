import Foundation

/// 顔の部品の番号。名前と役職だけから決める（犯人かどうかは渡さない）。Web 版（docs/app.js）と同じ計算。
nonisolated struct FaceSpec: Codable, Hashable, Sendable {
    static let hairCount = 6, accessoryCount = 5, skinCount = 4, topCount = 6

    var hair: Int       // 0 ボブ 1 短髪 2 つんつん 3 おだんご 4 長髪 5 ひげ+短髪
    var accessory: Int  // 0 なし 1 眼鏡 2 帽子 3 バンダナ 4 ヘッドホン
    var skin: Int
    var top: Int

    init(hair: Int, accessory: Int, skin: Int, top: Int) {
        self.hair = hair; self.accessory = accessory; self.skin = skin; self.top = top
    }

    init(name: String, role: String = "") {
        var h = Self.hash(name + "|" + role)
        func take(_ n: Int) -> Int { let r = Int(h % UInt32(n)); h /= UInt32(n); return r }
        hair = take(Self.hairCount)
        accessory = take(Self.accessoryCount)
        skin = take(Self.skinCount)
        top = take(Self.topCount)
    }

    /// 同じ事件の中で見分けがつくように、髪と小物の組が重なったら後の人の髪をずらす
    static func cast(_ people: [(name: String, role: String)]) -> [FaceSpec] {
        var used: Set<Int> = [], tops: Set<Int> = []
        return people.map { p in
            var f = FaceSpec(name: p.name, role: p.role)
            for _ in 0..<hairCount where used.contains(f.hair) { f.hair = (f.hair + 1) % hairCount }
            for _ in 0..<topCount where tops.contains(f.top) { f.top = (f.top + 1) % topCount }
            used.insert(f.hair); tops.insert(f.top)
            return f
        }
    }

    /// FNV-1a 32bit（UTF-8）+ 仕上げの攪拌
    static func hash(_ s: String) -> UInt32 {
        var h: UInt32 = 2_166_136_261
        for b in s.utf8 { h ^= UInt32(b); h = h &* 16_777_619 }
        h ^= h >> 16; h = h &* 0x45d9f3b; h ^= h >> 16
        return h
    }
}

nonisolated extension CaseFile {
    /// persons と同じ順
    var faces: [FaceSpec] { FaceSpec.cast(persons.map { ($0.name, $0.role) }) }
}
