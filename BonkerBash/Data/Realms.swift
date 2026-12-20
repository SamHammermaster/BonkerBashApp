import Foundation

nonisolated enum RealmId: String, Codable, Hashable, Sendable {
    case earth, badlands, mountains, clouds
}

nonisolated struct RealmDefinition: Equatable, Sendable {
    let id: RealmId
    let name: String
    let minTrophies: Int
    let nextTrophies: Int?
    let description: String
    let accentHex: String
    let available: Bool
}

nonisolated struct RealmProgress: Equatable, Sendable {
    let current: RealmDefinition
    let next: RealmDefinition?
    let progressPercent: Int
    let trophiesRemaining: Int
}

nonisolated enum RealmLadder {
    static let all: [RealmDefinition] = [
        RealmDefinition(
            id: .earth,
            name: "Earth Meadow",
            minTrophies: 0,
            nextTrophies: 1500,
            description: "Sun-lit cobblestones, lush grass tiles, and mossy earthen cover blocks.",
            accentHex: "#5db836",
            available: true
        ),
        RealmDefinition(
            id: .badlands,
            name: "Red Badlands",
            minTrophies: 1500,
            nextTrophies: 2500,
            description: "Terracotta canyons, cracked red clay, and sun-bleached mesas.",
            accentHex: "#d96b38",
            available: false
        ),
        RealmDefinition(
            id: .mountains,
            name: "Frosty Peaks",
            minTrophies: 2500,
            nextTrophies: 3500,
            description: "Slate stone plateaus, snow-dusted ridges, and glowing crystal outcrops.",
            accentHex: "#5697d4",
            available: false
        ),
        RealmDefinition(
            id: .clouds,
            name: "Sky Sanctum",
            minTrophies: 3500,
            nextTrophies: nil,
            description: "Floating pastel cloud-islands, golden temple tiles, and drifting mist.",
            accentHex: "#e6b235",
            available: false
        ),
    ]

    static func realm(for trophies: Int) -> RealmDefinition {
        var current = all[0]
        for realm in all where trophies >= realm.minTrophies {
            current = realm
        }
        return current
    }

    static func progress(for trophies: Int) -> RealmProgress {
        let safeTrophies = max(0, trophies)
        var currentIndex = 0
        for (index, realm) in all.enumerated() where safeTrophies >= realm.minTrophies {
            currentIndex = index
        }
        let current = all[currentIndex]
        let next = currentIndex + 1 < all.count ? all[currentIndex + 1] : nil
        guard let next else {
            return RealmProgress(current: current, next: nil, progressPercent: 100, trophiesRemaining: 0)
        }
        let span = max(1, next.minTrophies - current.minTrophies)
        let raw = Double(safeTrophies - current.minTrophies) / Double(span) * 100
        let percent = min(100, max(0, Int(raw.rounded())))
        return RealmProgress(
            current: current,
            next: next,
            progressPercent: percent,
            trophiesRemaining: max(0, next.minTrophies - safeTrophies)
        )
    }
}
