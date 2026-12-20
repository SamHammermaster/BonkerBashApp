import Foundation

/// Portrait arena: 9 columns × 16 rows. Blue occupies the bottom half, Red the top.
nonisolated enum MapConstants {
    static let mapWidth = 9
    static let halfHeight = 8
    static let stitchedHeight = halfHeight * 2
    static let connectorGateCols: [Int] = [1, 4, 7]

    /// Landscape source dimensions used internally before the 90° CCW portrait rotation.
    static let landscapeHalfWidth = 8
    static let landscapeMapHeight = 9

    static let halfOpennessLabels: [HalfOpenness: String] = [
        .open: "Open",
        .balanced: "Balanced",
        .maze: "Corridor",
    ]

    static let allOpennessProfiles: [HalfOpenness] = [.open, .balanced, .maze]

    static let archetypes: [MapArchetypeId: ArchetypeDescriptor] = [
        .openCourtyard: ArchetypeDescriptor(id: .openCourtyard, name: "Open Courtyard", tagline: "Wide battle lanes with clean corner cover blocks"),
        .twinBastions: ArchetypeDescriptor(id: .twinBastions, name: "Twin Bastions", tagline: "Two bold brick strongpoints splitting three tactical lanes"),
        .bunkerFlanks: ArchetypeDescriptor(id: .bunkerFlanks, name: "Bunker Flanks", tagline: "L-shaped brick bunkers guarding wide flanking pockets"),
        .centerBulwark: ArchetypeDescriptor(id: .centerBulwark, name: "Center Bulwark", tagline: "A central stone wall forcing decisive north-south splits"),
        .switchbackCorridors: ArchetypeDescriptor(id: .switchbackCorridors, name: "Switchback Maze", tagline: "Staggered brick corridor walls with tight flanking turns"),
        .canyonChokes: ArchetypeDescriptor(id: .canyonChokes, name: "Canyon Chokes", tagline: "Strong choke-point walls funneling pushes into narrow gates"),
    ]

    static let archetypesByOpenness: [HalfOpenness: [MapArchetypeId]] = [
        .open: [.openCourtyard, .twinBastions],
        .balanced: [.twinBastions, .bunkerFlanks, .centerBulwark],
        .maze: [.switchbackCorridors, .canyonChokes, .bunkerFlanks],
    ]
}

nonisolated struct ArchetypeDescriptor: Equatable, Sendable {
    let id: MapArchetypeId
    let name: String
    let tagline: String
}
