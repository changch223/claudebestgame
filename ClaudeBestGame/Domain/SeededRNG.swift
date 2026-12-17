import Foundation

/// SplitMix64。起動ごとに変わる hashValue は使わず、完全に決定的。
nonisolated struct SplitMix64: RandomNumberGenerator, Sendable {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    /// 文字列から決定的なシード（FNV-1a 64bit）を作る
    init(seedString: String) {
        var h: UInt64 = 0xcbf29ce484222325
        for b in seedString.utf8 {
            h ^= UInt64(b)
            h = h &* 0x100000001b3
        }
        self.init(seed: h)
    }

    mutating func next() -> UInt64 {
        state = state &+ 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    /// 0..<n
    mutating func below(_ n: Int) -> Int {
        precondition(n > 0)
        return Int(next() % UInt64(n))
    }

    mutating func chance(_ p: Double) -> Bool {
        Double(next() % 1_000_000) / 1_000_000 < p
    }

    mutating func pick<T>(_ array: [T]) -> T {
        array[below(array.count)]
    }

    /// Fisher-Yates（アルゴリズムを固定して OS 差を避ける）
    mutating func shuffled<T>(_ array: [T]) -> [T] {
        var a = array
        if a.count < 2 { return a }
        for i in stride(from: a.count - 1, to: 0, by: -1) {
            a.swapAt(i, below(i + 1))
        }
        return a
    }
}
