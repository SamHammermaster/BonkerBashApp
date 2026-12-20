import Foundation

nonisolated enum BonkerId: String, CaseIterable, Codable, Hashable, Sendable {
    case grumple, plonker, pricklet, splort, bonklet
}

nonisolated enum BonkerClassId: String, Codable, Hashable, Sendable {
    case brawler, chonker, slinger, whomper, mobber
}

nonisolated enum OrderCategory: String, Codable, Hashable, Sendable {
    case melee, ranged
}

nonisolated struct BonkerDefinition: Equatable, Sendable {
    let id: BonkerId
    let name: String
    let classId: BonkerClassId
    let className: String
    let shortRole: String
    let roleTitle: String
    let squadSizeLabel: String
    let baseSquadSize: Int
    let orderCategory: OrderCategory
    let personality: String
    let basicAttack: String
    let badgeColor: String
    let cardBgTop: String
    let cardBgBottom: String
}

nonisolated enum BonkerRoster {
    static let all: [BonkerDefinition] = [
        BonkerDefinition(
            id: .grumple,
            name: "Grumple",
            classId: .brawler,
            className: "Brawler",
            shortRole: "Brawler",
            roleTitle: "All-Rounder",
            squadSizeLabel: "3 units",
            baseSquadSize: 3,
            orderCategory: .melee,
            personality: "Grumpy, impatient, and always ready to throw hands.",
            basicAttack: "Swings its oversized gloved fists at nearby enemies.",
            badgeColor: "#e0483e",
            cardBgTop: "#fff3d6",
            cardBgBottom: "#f2d39c"
        ),
        BonkerDefinition(
            id: .plonker,
            name: "Plonker",
            classId: .chonker,
            className: "Chonker",
            shortRole: "Tank",
            roleTitle: "Heavy Frontliner",
            squadSizeLabel: "1–2 units",
            baseSquadSize: 1,
            orderCategory: .melee,
            personality: "Quiet, protective, and completely impossible to rush.",
            basicAttack: "Slams one enemy with a heavy shell shove that knocks them backward.",
            badgeColor: "#3687e6",
            cardBgTop: "#e8f4ff",
            cardBgBottom: "#c5e0f7"
        ),
        BonkerDefinition(
            id: .pricklet,
            name: "Pricklet",
            classId: .slinger,
            className: "Slinger",
            shortRole: "Ranged",
            roleTitle: "Backline Striker",
            squadSizeLabel: "3 units",
            baseSquadSize: 3,
            orderCategory: .ranged,
            personality: "Alert, prickly, and prefers keeping trouble at arm’s length.",
            basicAttack: "Fires sharp natural spines across open sightlines.",
            badgeColor: "#eb8d25",
            cardBgTop: "#fff2d8",
            cardBgBottom: "#f3d199"
        ),
        BonkerDefinition(
            id: .splort,
            name: "Splort",
            classId: .whomper,
            className: "Whomper",
            shortRole: "Melee AOE",
            roleTitle: "Spin AOE Bruiser",
            squadSizeLabel: "1–2 units",
            baseSquadSize: 1,
            orderCategory: .melee,
            personality: "Bouncy, goofy, and gleefully messy.",
            basicAttack: "Spins its wobbly slime body in a 360° whirl, damaging all nearby enemies.",
            badgeColor: "#48b83c",
            cardBgTop: "#e7fae4",
            cardBgBottom: "#bce8b6"
        ),
        BonkerDefinition(
            id: .bonklet,
            name: "Bonklet",
            classId: .mobber,
            className: "Mobber",
            shortRole: "Swarm",
            roleTitle: "Fast Pack",
            squadSizeLabel: "5–6 units",
            baseSquadSize: 5,
            orderCategory: .melee,
            personality: "Fearless, stubborn, and hilariously overconfident.",
            basicAttack: "Charges headfirst into nearby targets in a noisy pack.",
            badgeColor: "#8d5ae0",
            cardBgTop: "#f3eaff",
            cardBgBottom: "#d8c2fa"
        ),
    ]

    static let byId: [BonkerId: BonkerDefinition] = Dictionary(
        uniqueKeysWithValues: all.map { ($0.id, $0) }
    )

    static let defaultSquad: SquadTuple = [.grumple, .plonker, .pricklet, .splort]

    static let slotBadgeColors: [String] = ["#e0483e", "#3687e6", "#eb8d25", "#48b83c"]

    static func definition(for id: BonkerId) -> BonkerDefinition {
        byId[id]!
    }
}

nonisolated struct SquadTuple: Equatable, Hashable, Sendable {
    var ids: [BonkerId]

    init(_ a: BonkerId, _ b: BonkerId, _ c: BonkerId, _ d: BonkerId) {
        ids = [a, b, c, d]
    }

    init(_ ids: [BonkerId]) {
        precondition(ids.count == 4, "SquadTuple requires exactly 4 Bonkers")
        self.ids = ids
    }

    subscript(_ index: Int) -> BonkerId { ids[index] }

    func contains(_ id: BonkerId) -> Bool { ids.contains(id) }
}

nonisolated extension SquadTuple: Codable {
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let ids = try container.decode([BonkerId].self)
        guard ids.count == 4 else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "SquadTuple requires exactly 4 Bonkers"
            )
        }
        self.ids = ids
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(ids)
    }
}

nonisolated extension SquadTuple: ExpressibleByArrayLiteral {
    init(arrayLiteral elements: BonkerId...) {
        self.init(elements)
    }
}
