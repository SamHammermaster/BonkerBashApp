import Foundation

nonisolated enum MeleeOrderId: String, Codable, Hashable, Sendable {
    case aggressive, neutral, supportive
}

nonisolated enum RangedOrderId: String, Codable, Hashable, Sendable {
    case steady, burst, hold
}

nonisolated enum TroopOrderId: String, Codable, Hashable, Sendable, CaseIterable {
    case aggressive, neutral, supportive, steady, burst, hold

    var category: OrderCategory {
        switch self {
        case .aggressive, .neutral, .supportive: return .melee
        case .steady, .burst, .hold: return .ranged
        }
    }
}

nonisolated enum OrderPosture: String, Sendable {
    case charge, march, guardPosture = "guard", steady, burst, anchor
}

nonisolated struct TroopOrderDefinition: Equatable, Sendable {
    let id: TroopOrderId
    let category: OrderCategory
    let label: String
    let shortLabel: String
    let summary: String
    let badgeColor: String
    let posture: OrderPosture
}

nonisolated enum TroopOrders {
    static let melee: [TroopOrderDefinition] = [
        TroopOrderDefinition(id: .aggressive, category: .melee, label: "Aggressive", shortLabel: "Aggro", summary: "Spots fights from wider range and charges in early; resumes path after.", badgeColor: "#e0483e", posture: .charge),
        TroopOrderDefinition(id: .neutral, category: .melee, label: "Neutral", shortLabel: "Path", summary: "Follows its directional guide, stops to fight enemies met along the way, then resumes.", badgeColor: "#3687e6", posture: .march),
        TroopOrderDefinition(id: .supportive, category: .melee, label: "Supportive", shortLabel: "Guard", summary: "Stays near allies & cover, intercepting nearby threats before continuing.", badgeColor: "#3aa856", posture: .guardPosture),
    ]

    static let ranged: [TroopOrderDefinition] = [
        TroopOrderDefinition(id: .steady, category: .ranged, label: "Steady", shortLabel: "Steady", summary: "Prioritizes firing at targets in range, advancing cautiously along its path between fights.", badgeColor: "#3687e6", posture: .steady),
        TroopOrderDefinition(id: .burst, category: .ranged, label: "Burst", shortLabel: "Burst", summary: "Loads a 2–3 shot spike volley whenever foes are in range, then reloads.", badgeColor: "#eb8d25", posture: .burst),
        TroopOrderDefinition(id: .hold, category: .ranged, label: "Hold / Anchor", shortLabel: "Hold", summary: "Fights any threats in range and anchors at path end behind cover rather than chasing.", badgeColor: "#7b5cd6", posture: .anchor),
    ]

    static let all: [TroopOrderDefinition] = melee + ranged

    static let byId: [TroopOrderId: TroopOrderDefinition] = Dictionary(
        uniqueKeysWithValues: all.map { ($0.id, $0) }
    )

    static func orders(for category: OrderCategory) -> [TroopOrderDefinition] {
        category == .melee ? melee : ranged
    }

    static func orders(for bonkerId: BonkerId) -> [TroopOrderDefinition] {
        orders(for: BonkerRoster.definition(for: bonkerId).orderCategory)
    }

    static func defaultOrder(for bonkerId: BonkerId) -> TroopOrderId {
        switch BonkerRoster.definition(for: bonkerId).classId {
        case .brawler: return .neutral
        case .chonker: return .supportive
        case .mobber: return .aggressive
        case .slinger: return .steady
        case .whomper: return .aggressive
        }
    }

    static func isValid(bonkerId: BonkerId, order: TroopOrderId) -> Bool {
        BonkerRoster.definition(for: bonkerId).orderCategory == order.category
    }
}
