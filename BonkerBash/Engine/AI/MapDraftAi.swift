import Foundation

/// Deterministic Red map-half draft heuristics for Play Now vs AI.
/// Web currently pre-picks with `rng.fork('opponent-pick').int(0, 2)`; iOS scores
/// the three Red options from terrain metrics so the opponent plays a readable half.
nonisolated enum MapDraftAi {
    /// Preferred Red openness. Matches the web Play Now hidden-half default (`balanced`).
    static let preferredOpenness: HalfOpenness = .balanced

    /// Preferred Red archetype. Matches web `STANDARD_HIDDEN_RED_HALF` (`twin-bastions`).
    static let preferredArchetype: MapArchetypeId = .twinBastions

    static func chooseOpponentRedIndex(matchSeed: String, redOptions: [MapHalf]) -> Int {
        precondition(!redOptions.isEmpty, "Red draft options must not be empty.")
        var rng = SeededRng(seed: "ai-draft:\(matchSeed)")
        var bestIndex = 0
        var bestScore = -Double.infinity
        for (index, half) in redOptions.enumerated() {
            let score = scoreRedHalf(half, rng: &rng)
            if score > bestScore {
                bestScore = score
                bestIndex = index
            }
        }
        return bestIndex
    }

    static func scoreRedHalf(_ half: MapHalf, rng: inout SeededRng) -> Double {
        var score = rng.next() * 0.35

        switch half.openness {
        case .balanced:
            score += 2.2
        case .open:
            score += 1.15
        case .maze:
            score += 0.85
        }

        if half.archetype == preferredArchetype {
            score += 0.7
        } else if half.archetype == .bunkerFlanks || half.archetype == .centerBulwark {
            score += 0.35
        }

        // Prefer a readable half: enough floor to path, enough walls to hold lanes.
        let walkable = Double(half.metrics.walkablePercent)
        score += max(0, 1.0 - abs(walkable - 62) / 40.0) * 0.9

        // Shorter midline routes keep Round 1 fights from stalling in portrait.
        score += max(0, 10.0 - Double(half.metrics.shortestMidlineSteps)) * 0.06

        if half.deployZones.count >= 3 {
            score += 0.25
        }
        return score
    }
}
