import Foundation

/// Deterministic seeded PRNG matching web `prng.ts` (FNV-1a + Mulberry32).
nonisolated struct SeededRng {
    private var state: UInt32

    init(seed: String) {
        state = SeededRng.hashSeed(seed)
    }

    init(numericSeed: UInt32) {
        state = numericSeed == 0 ? 0x9e37_79b9 : numericSeed
    }

    static func hashSeed(_ seed: String) -> UInt32 {
        var h: UInt32 = 2_166_136_261
        for unit in seed.utf16 {
            h ^= UInt32(unit)
            h = h &* 16_777_619
        }
        return h == 0 ? 0x9e37_79b9 : h
    }

    static func hashSeed(_ seed: Int) -> UInt32 {
        hashSeed(String(seed))
    }

    mutating func next() -> Double {
        state = state &+ 0x6d2b_79f5
        var t = state
        t = (t ^ (t >> 15)) &* (t | 1)
        t ^= t &+ ((t ^ (t >> 7)) &* (t | 61))
        return Double(t ^ (t >> 14)) / 4_294_967_296.0
    }

    mutating func int(_ min: Int, _ max: Int) -> Int {
        let lo = Int(ceil(Double(Swift.min(min, max))))
        let hi = Int(floor(Double(Swift.max(min, max))))
        return lo + Int(floor(next() * Double(hi - lo + 1)))
    }

    mutating func chance(_ probability: Double) -> Bool {
        next() < probability
    }

    mutating func pick<T>(_ items: [T]) -> T {
        precondition(!items.isEmpty, "Cannot pick from an empty array.")
        return items[Int(floor(next() * Double(items.count)))]
    }

    mutating func shuffle<T>(_ items: [T]) -> [T] {
        var copy = items
        if copy.count <= 1 { return copy }
        for i in stride(from: copy.count - 1, through: 1, by: -1) {
            let j = Int(floor(next() * Double(i + 1)))
            copy.swapAt(i, j)
        }
        return copy
    }

    func fork(_ salt: String) -> SeededRng {
        let mixed = state ^ SeededRng.hashSeed(salt)
        return SeededRng(numericSeed: mixed == 0 ? 0xa5a5_a5a5 : mixed)
    }

    func fork(_ salt: Int) -> SeededRng {
        fork(String(salt))
    }
}

nonisolated enum MatchSeedFormat {
    static func format(_ numericSeed: Int) -> String {
        let normalized = (abs(numericSeed) % 899_999) + 100_000
        return "BB-\(normalized)"
    }
}
