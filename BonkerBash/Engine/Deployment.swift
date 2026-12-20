import Foundation

nonisolated enum PathFollowPolicy: String, Sendable {
    case combatPriorityThenResume = "combat-priority-then-resume"
}

nonisolated struct DeployedSquad: Equatable, Sendable {
    var id: String
    var side: ArenaSide
    var turnNumber: Int
    var squadIndex: Int
    var bonkerId: BonkerId
    var unitCount: Int
    var tier: SquadTier
    var deployZone: GridCoord
    var waypoints: [ArenaPoint]
    var routedPath: [ArenaPoint]
    var pathLengthTiles: Double
    var pathFollowPolicy: PathFollowPolicy
    var order: TroopOrderId
}

nonisolated enum Round1DeploymentPhase: String, Sendable {
    case deploying
    case readyForCombat = "ready-for-combat"
}

nonisolated struct Round1DeploymentState: Equatable, Sendable {
    var matchSeed: String
    var round: Int
    var arena: StitchedArena
    var blueDeck: SquadTuple
    var redDeck: SquadTuple
    var turnIndex: Int
    var phase: Round1DeploymentPhase
    var activeSide: ArenaSide?
    var deployedSquads: [DeployedSquad]
}

nonisolated struct DeploySquadInput: Equatable, Sendable {
    var side: ArenaSide
    var bonkerId: BonkerId
    var deployZone: GridCoord
    var rawPath: [ArenaPoint]
    var order: TroopOrderId
}

nonisolated struct DeployValidationResult: Equatable, Sendable {
    var valid: Bool
    var error: String?
}

nonisolated enum Deployment {
    static let round1SquadsPerSide = 3
    static let round1TotalTurns = 6
    static let round1TurnOrder: [ArenaSide] = [.blue, .red, .blue, .red, .blue, .red]
    static let defaultPathFollowPolicy: PathFollowPolicy = .combatPriorityThenResume

    static func generateOpponentDeck(matchSeed: String) -> SquadTuple {
        var rng = SeededRng(seed: "opponent-deck:\(matchSeed)")
        let shuffled = rng.shuffle(BonkerRoster.all.map(\.id))
        return SquadTuple(Array(shuffled.prefix(4)))
    }

    static func createRound1(arena: StitchedArena, matchSeed: String, blueDeck: SquadTuple, redDeck: SquadTuple? = nil) -> Round1DeploymentState {
        Round1DeploymentState(
            matchSeed: matchSeed,
            round: 1,
            arena: arena,
            blueDeck: blueDeck,
            redDeck: redDeck ?? generateOpponentDeck(matchSeed: matchSeed),
            turnIndex: 0,
            phase: .deploying,
            activeSide: round1TurnOrder[0],
            deployedSquads: []
        )
    }

    static func deployZones(for side: ArenaSide, arena: StitchedArena) -> [GridCoord] {
        side == .blue ? arena.blueDeployZones : arena.redDeployZones
    }

    static func squads(for side: ArenaSide, state: Round1DeploymentState) -> [DeployedSquad] {
        state.deployedSquads.filter { $0.side == side }
    }

    static func availableDeployZones(state: Round1DeploymentState, side: ArenaSide) -> [GridCoord] {
        let occupied = Set(
            state.deployedSquads
                .filter { $0.side == side }
                .map { Pathfinding.coordKey($0.deployZone.col, $0.deployZone.row) }
        )
        return deployZones(for: side, arena: state.arena).filter {
            !occupied.contains(Pathfinding.coordKey($0.col, $0.row))
        }
    }

    static func validate(_ state: Round1DeploymentState, input: DeploySquadInput) -> DeployValidationResult {
        if state.phase != .deploying || state.activeSide == nil {
            return DeployValidationResult(valid: false, error: "Round 1 deployment is already complete.")
        }
        if input.side != state.activeSide {
            return DeployValidationResult(valid: false, error: "It is currently \(state.activeSide!.rawValue.uppercased())'s turn to deploy.")
        }
        let deck = input.side == .blue ? state.blueDeck : state.redDeck
        if !deck.contains(input.bonkerId) {
            return DeployValidationResult(valid: false, error: "\(input.bonkerId.rawValue) is not in \(input.side.rawValue.uppercased())'s 4-card deck.")
        }
        if !TroopOrders.isValid(bonkerId: input.bonkerId, order: input.order) {
            let bonker = BonkerRoster.definition(for: input.bonkerId)
            return DeployValidationResult(valid: false, error: "Order \"\(input.order.rawValue)\" is not valid for \(bonker.name) (\(bonker.orderCategory.rawValue)).")
        }
        let sideZones = deployZones(for: input.side, arena: state.arena)
        let targetKey = Pathfinding.coordKey(input.deployZone.col, input.deployZone.row)
        if !sideZones.contains(where: { Pathfinding.coordKey($0.col, $0.row) == targetKey }) {
            return DeployValidationResult(valid: false, error: "Tile (\(input.deployZone.col), \(input.deployZone.row)) is not a valid \(input.side.rawValue.uppercased()) deployment zone.")
        }
        if state.deployedSquads.contains(where: { $0.side == input.side && Pathfinding.coordKey($0.deployZone.col, $0.deployZone.row) == targetKey }) {
            return DeployValidationResult(valid: false, error: "Deployment zone (\(input.deployZone.col), \(input.deployZone.row)) is already occupied.")
        }
        return DeployValidationResult(valid: true, error: nil)
    }

    static func commit(_ state: Round1DeploymentState, input: DeploySquadInput) throws -> Round1DeploymentState {
        let check = validate(state, input: input)
        if !check.valid {
            throw EngineError.invalidDeployment(check.error ?? "Invalid squad deployment.")
        }
        let bonker = BonkerRoster.definition(for: input.bonkerId)
        let smoothed = PathSmoothing.smoothAndSnapPath(
            arena: state.arena,
            origin: input.deployZone,
            rawPoints: input.rawPath,
            side: input.side,
            orderCategory: bonker.orderCategory
        )
        let squadIndex = squads(for: input.side, state: state).count + 1
        let deployed = DeployedSquad(
            id: "r1-\(input.side.rawValue)-\(squadIndex)",
            side: input.side,
            turnNumber: state.turnIndex + 1,
            squadIndex: squadIndex,
            bonkerId: input.bonkerId,
            unitCount: bonker.baseSquadSize,
            tier: .one,
            deployZone: input.deployZone,
            waypoints: smoothed.waypoints,
            routedPath: smoothed.routedPath,
            pathLengthTiles: smoothed.pathLengthTiles,
            pathFollowPolicy: defaultPathFollowPolicy,
            order: input.order
        )
        var next = state
        next.turnIndex += 1
        let isComplete = next.turnIndex >= round1TotalTurns
        next.phase = isComplete ? .readyForCombat : .deploying
        next.activeSide = isComplete ? nil : round1TurnOrder[next.turnIndex]
        next.deployedSquads.append(deployed)
        return next
    }
}

nonisolated enum EngineError: Error, Equatable {
    case invalidDeployment(String)
    case invalidEscalation(String)
    case invalidMatch(String)
}
