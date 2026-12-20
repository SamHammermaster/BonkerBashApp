import Foundation

nonisolated enum MatchPhase: String, Sendable {
    case combat
    case roundResult = "round-result"
    case escalationDraft = "escalation-draft"
    case matchEnd = "match-end"
}

nonisolated struct RoundRecord: Equatable, Sendable {
    var round: Int
    var outcome: CombatRoundOutcome
    var blueWinsAfter: Int
    var redWinsAfter: Int
}

nonisolated struct MatchRewards: Equatable, Sendable {
    var winner: ArenaSide
    var trophyDelta: Int
    var sparksEarned: Int
    var roundsPlayed: Int
    var blueWins: Int
    var redWins: Int
}

nonisolated struct MatchState: Equatable, Sendable {
    var matchSeed: String
    var arena: StitchedArena
    var blueDeck: SquadTuple
    var redDeck: SquadTuple
    var round: Int
    var phase: MatchPhase
    var blueWins: Int
    var redWins: Int
    var squads: [MatchSquad]
    var customBlueDeployZones: [GridCoord]
    var customRedDeployZones: [GridCoord]
    var blueTroopTiers: [BonkerId: SquadTier]
    var redTroopTiers: [BonkerId: SquadTier]
    var roundHistory: [RoundRecord]
    var lastOutcome: CombatRoundOutcome?
    var blueComebackBonus: Bool
    var pendingDeployPointChoices: [NewDeployPointOption]
    var blueOffers: [ChaosOffer]
    var bluePicksRemaining: Int
    var bluePicksDoneThisRound: Int
    var blueOfferedDoubleThisRound: Bool
    var recentBlueEscalations: [AppliedEscalationSummary]
    var recentRedEscalations: [AppliedEscalationSummary]
    var recentRedDeployPoint: GridCoord?
    var rewards: MatchRewards?
}

nonisolated enum MatchFsm {
    static let winsTarget = 4
    static let maxRounds = 9

    static func createFromRound1(matchSeed: String, arena: StitchedArena, blueDeck: SquadTuple, redDeck: SquadTuple, round1Squads: [DeployedSquad]) -> MatchState {
        MatchState(
            matchSeed: matchSeed,
            arena: arena,
            blueDeck: blueDeck,
            redDeck: redDeck,
            round: 1,
            phase: .combat,
            blueWins: 0,
            redWins: 0,
            squads: round1Squads.map(MatchSquad.fromRound1),
            customBlueDeployZones: [],
            customRedDeployZones: [],
            blueTroopTiers: Escalation.createInitialTroopTiers(),
            redTroopTiers: Escalation.createInitialTroopTiers(),
            roundHistory: [],
            lastOutcome: nil,
            blueComebackBonus: false,
            pendingDeployPointChoices: [],
            blueOffers: [],
            bluePicksRemaining: 0,
            bluePicksDoneThisRound: 0,
            blueOfferedDoubleThisRound: false,
            recentBlueEscalations: [],
            recentRedEscalations: [],
            recentRedDeployPoint: nil,
            rewards: nil
        )
    }

    static func computeRewards(winner: ArenaSide, blueWins: Int, redWins: Int, roundsPlayed: Int, currentTrophies: Int = 0) -> MatchRewards {
        if winner == .blue {
            return MatchRewards(winner: winner, trophyDelta: 30, sparksEarned: 45 + blueWins * 10, roundsPlayed: roundsPlayed, blueWins: blueWins, redWins: redWins)
        }
        let rawLoss = currentTrophies < 100 ? -6 : -15
        return MatchRewards(
            winner: winner,
            trophyDelta: max(-currentTrophies, rawLoss),
            sparksEarned: 18 + blueWins * 8,
            roundsPlayed: roundsPlayed,
            blueWins: blueWins,
            redWins: redWins
        )
    }

    static func recordCombatRoundResult(_ state: MatchState, outcome: CombatRoundOutcome, currentPlayerTrophies: Int = 0) -> MatchState {
        if state.phase != .combat { return state }
        var next = state
        next.blueWins += outcome.winner == .blue ? 1 : 0
        next.redWins += outcome.winner == .red ? 1 : 0
        next.roundHistory.append(RoundRecord(round: state.round, outcome: outcome, blueWinsAfter: next.blueWins, redWinsAfter: next.redWins))
        next.lastOutcome = outcome

        let matchOver = next.blueWins >= winsTarget || next.redWins >= winsTarget || state.round >= maxRounds
        if matchOver {
            let matchWinner: ArenaSide = next.blueWins > next.redWins ? .blue : next.redWins > next.blueWins ? .red : outcome.winner
            next.phase = .matchEnd
            next.rewards = computeRewards(winner: matchWinner, blueWins: next.blueWins, redWins: next.redWins, roundsPlayed: state.round, currentTrophies: currentPlayerTrophies)
            return next
        }
        next.phase = .roundResult
        return next
    }

    static func advanceToNextRoundEscalation(_ state: MatchState) throws -> MatchState {
        if state.phase != .roundResult { return state }
        var next = state
        let nextRound = state.round + 1
        let blueLostLastRound = state.lastOutcome?.winner == .red
        let redLostLastRound = state.lastOutcome?.winner == .blue
        let blueTotalPicks = Escalation.picksForSide(lostLastRound: blueLostLastRound)
        let redTotalPicks = Escalation.picksForSide(lostLastRound: redLostLastRound)

        var pendingDeployPointChoices: [NewDeployPointOption] = []
        var recentRedDeployPoint: GridCoord?

        if nextRound == Escalation.newDeployPointRound {
            let redDpOptions = Escalation.generateNewDeployPointOptions(matchSeed: state.matchSeed, arena: state.arena, customZones: next.customRedDeployZones, side: .red)
            if !redDpOptions.isEmpty {
                let redPicked = EscalationAi.chooseOpponentNewDeployPoint(matchSeed: state.matchSeed, arena: state.arena, squads: next.squads, options: redDpOptions)
                recentRedDeployPoint = redPicked.coord
                next.customRedDeployZones.append(redPicked.coord)
            }
            pendingDeployPointChoices = Escalation.generateNewDeployPointOptions(matchSeed: state.matchSeed, arena: state.arena, customZones: next.customBlueDeployZones, side: .blue)
        }

        var redOfferedDoubleThisRound = false
        var redUpgradesPickedThisRound = 0
        var redSummaries: [AppliedEscalationSummary] = []

        for p in 0..<redTotalPicks {
            let redSquads = next.squads.filter { $0.side == .red }
            let redOffers = Escalation.generateChaosOffers(
                matchSeed: state.matchSeed,
                round: nextRound,
                side: .red,
                sideDeck: state.redDeck,
                sideSquads: redSquads,
                sideTroopTiers: next.redTroopTiers,
                pickIndex: p,
                alreadyOfferedDoubleThisRound: redOfferedDoubleThisRound,
                upgradesPickedThisRound: redUpgradesPickedThisRound
            )
            if redOffers.contains(where: { $0.kind == .doubleTroop }) {
                redOfferedDoubleThisRound = true
            }
            let aiChoice = EscalationAi.chooseOpponentEscalation(
                matchSeed: state.matchSeed,
                round: nextRound,
                pickIndex: p,
                arena: state.arena,
                squads: next.squads,
                customRedDeployZones: next.customRedDeployZones,
                offers: redOffers,
                lastOutcome: state.lastOutcome
            )
            let applied = try Escalation.applyChaosOffer(
                arena: state.arena,
                round: nextRound,
                side: .red,
                squads: next.squads,
                sideTroopTiers: next.redTroopTiers,
                customBlueDeployZones: next.customBlueDeployZones,
                customRedDeployZones: next.customRedDeployZones,
                offer: aiChoice.offer,
                selection: aiChoice.selection
            )
            next.squads = applied.squads
            next.redTroopTiers = applied.sideTroopTiers
            next.customBlueDeployZones = applied.customBlueDeployZones
            next.customRedDeployZones = applied.customRedDeployZones
            if aiChoice.offer.kind == .upgradeTroop {
                redUpgradesPickedThisRound += 1
            }
            redSummaries.append(applied.summary)
        }

        let blueSquads = next.squads.filter { $0.side == .blue }
        let blueOffers = Escalation.generateChaosOffers(
            matchSeed: state.matchSeed,
            round: nextRound,
            side: .blue,
            sideDeck: state.blueDeck,
            sideSquads: blueSquads,
            sideTroopTiers: state.blueTroopTiers,
            pickIndex: 0
        )

        next.round = nextRound
        next.phase = .escalationDraft
        next.blueComebackBonus = blueLostLastRound
        next.pendingDeployPointChoices = pendingDeployPointChoices
        next.blueOffers = blueOffers
        next.bluePicksRemaining = blueTotalPicks
        next.bluePicksDoneThisRound = 0
        next.blueOfferedDoubleThisRound = blueOffers.contains { $0.kind == .doubleTroop }
        next.recentBlueEscalations = []
        next.recentRedEscalations = redSummaries
        next.recentRedDeployPoint = recentRedDeployPoint
        return next
    }

    static func commitBlueNewDeployPoint(_ state: MatchState, optionId: String) throws -> MatchState {
        if state.phase != .escalationDraft || state.pendingDeployPointChoices.isEmpty {
            throw EngineError.invalidMatch("No pending Blue deploy point choice available.")
        }
        guard let chosen = state.pendingDeployPointChoices.first(where: { $0.id == optionId }) else {
            throw EngineError.invalidMatch("Selected deploy point option was not found in pendingDeployPointChoices.")
        }
        var next = state
        next.customBlueDeployZones.append(chosen.coord)
        next.pendingDeployPointChoices = []
        return next
    }

    static func commitBlueNewDeployPoint(_ state: MatchState, coord: GridCoord) throws -> MatchState {
        if state.phase != .escalationDraft || state.pendingDeployPointChoices.isEmpty {
            throw EngineError.invalidMatch("No pending Blue deploy point choice available.")
        }
        guard let chosen = state.pendingDeployPointChoices.first(where: { $0.coord.col == coord.col && $0.coord.row == coord.row }) else {
            throw EngineError.invalidMatch("Selected deploy point option was not found in pendingDeployPointChoices.")
        }
        return try commitBlueNewDeployPoint(state, optionId: chosen.id)
    }

    static func commitBlueEscalationPick(_ state: MatchState, selection: EscalationDraftSelection) throws -> MatchState {
        if state.phase != .escalationDraft || state.bluePicksRemaining <= 0 {
            throw EngineError.invalidMatch("No Blue escalation picks remaining.")
        }
        if !state.pendingDeployPointChoices.isEmpty {
            throw EngineError.invalidMatch("Must choose a new deploy point before spending Round 5 upgrade picks.")
        }
        guard let offer = state.blueOffers.first(where: { $0.id == selection.offerId }) else {
            throw EngineError.invalidMatch("Offer \"\(selection.offerId)\" not found in current Escalation Draft.")
        }
        let applied = try Escalation.applyChaosOffer(
            arena: state.arena,
            round: state.round,
            side: .blue,
            squads: state.squads,
            sideTroopTiers: state.blueTroopTiers,
            customBlueDeployZones: state.customBlueDeployZones,
            customRedDeployZones: state.customRedDeployZones,
            offer: offer,
            selection: selection
        )
        var next = state
        next.squads = applied.squads
        next.blueTroopTiers = applied.sideTroopTiers
        next.customBlueDeployZones = applied.customBlueDeployZones
        next.customRedDeployZones = applied.customRedDeployZones
        next.bluePicksRemaining -= 1
        next.bluePicksDoneThisRound += 1
        next.recentBlueEscalations.append(applied.summary)
        let upgradesPickedSoFar = next.recentBlueEscalations.filter { $0.offerKind == .upgradeTroop }.count
        if next.bluePicksRemaining > 0 {
            next.blueOffers = Escalation.generateChaosOffers(
                matchSeed: state.matchSeed,
                round: state.round,
                side: .blue,
                sideDeck: state.blueDeck,
                sideSquads: applied.squads.filter { $0.side == .blue },
                sideTroopTiers: applied.sideTroopTiers,
                pickIndex: next.bluePicksDoneThisRound,
                alreadyOfferedDoubleThisRound: state.blueOfferedDoubleThisRound,
                upgradesPickedThisRound: upgradesPickedSoFar
            )
            next.blueOfferedDoubleThisRound = state.blueOfferedDoubleThisRound || next.blueOffers.contains { $0.kind == .doubleTroop }
        } else {
            next.blueOffers = []
        }
        return next
    }

    static func tweakBlueSquadTactics(_ state: MatchState, squadId: String, order: TroopOrderId?, rawPath: [ArenaPoint]?) -> MatchState {
        if state.phase != .escalationDraft { return state }
        guard state.squads.contains(where: { $0.id == squadId && $0.side == .blue }) else { return state }
        var next = state
        next.squads = Escalation.updateSquadOrderAndPath(arena: state.arena, squads: state.squads, squadId: squadId, order: order, rawPath: rawPath)
        return next
    }

    static func startNextCombatRound(_ state: MatchState) -> MatchState {
        if state.phase != .escalationDraft || state.bluePicksRemaining > 0 || !state.pendingDeployPointChoices.isEmpty {
            return state
        }
        var next = state
        next.phase = .combat
        return next
    }
}
