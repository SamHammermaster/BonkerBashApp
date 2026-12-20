import Foundation

nonisolated enum EscalationStageMode: Equatable, Sendable {
    case chooseDeployPoint
    case chooseCard
    case placeNewTroop
    case ready
}

nonisolated enum EscalationArenaInteraction: Equatable, Sendable {
    case none
    case pickDeployPoint
    case placeNewTroop
    case tweakPath
}

/// Snapshot the arena host draws while the escalation draft is open.
nonisolated struct ArenaEscalationViewState: Equatable, Sendable {
    var arena: StitchedArena
    var squads: [DeployedSquad]
    var customBlueZones: [GridCoord]
    var customRedZones: [GridCoord]
    var selectedSquadId: String?
    var highlightedSquadIds: Set<String>
    var draftPreview: DeployedSquad?
    var placingZones: [GridCoord]
    var candidatePoints: [NewDeployPointOption]
    var interaction: EscalationArenaInteraction
    var stageMode: EscalationStageMode
}

extension MatchSquad {
    func asDeployedSquad() -> DeployedSquad {
        DeployedSquad(
            id: id,
            side: side,
            turnNumber: placedRound,
            squadIndex: squadIndex,
            bonkerId: bonkerId,
            unitCount: unitCount,
            tier: tier,
            deployZone: deployZone,
            waypoints: waypoints,
            routedPath: routedPath,
            pathLengthTiles: pathLengthTiles,
            pathFollowPolicy: pathFollowPolicy,
            order: order
        )
    }
}
