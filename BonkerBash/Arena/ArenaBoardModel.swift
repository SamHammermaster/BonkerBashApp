import Foundation

nonisolated enum ArenaPlayPhase: Equatable {
    case deploying
    case combat
}

/// Local Round 1 board used by the SceneKit diorama until the match HUD owns deploy flow.
nonisolated final class ArenaBoardModel {
    private(set) var matchSeed: String
    private(set) var deployment: Round1DeploymentState
    private(set) var draftZone: GridCoord?
    private(set) var draftPath: [ArenaPoint] = []
    private(set) var liveStroke: [ArenaPoint] = []
    private(set) var revealedRedIds: Set<String> = []
    private(set) var selectedBonkerId: BonkerId?
    var onChange: (() -> Void)?

    var remainingBlueBonkers: [BonkerId] {
        let used = Set(Deployment.squads(for: .blue, state: deployment).map(\.bonkerId))
        return deployment.blueDeck.ids.filter { !used.contains($0) }
    }

    /// Round 1 always deploys 3 squads, so the hand shows at most three remaining cards.
    var deployHand: [BonkerId] {
        Array(remainingBlueBonkers.prefix(3))
    }

    var arena: StitchedArena { deployment.arena }
    var playPhase: ArenaPlayPhase {
        deployment.phase == .readyForCombat ? .combat : .deploying
    }

    var isBlueTurn: Bool {
        deployment.phase == .deploying && deployment.activeSide == .blue
    }

    var availableBlueZones: [GridCoord] {
        guard isBlueTurn else { return [] }
        return Deployment.availableDeployZones(state: deployment, side: .blue)
    }

    var draftPreview: DeployedSquad? {
        guard let draftZone, let selectedBonkerId else { return nil }
        let bonker = BonkerRoster.definition(for: selectedBonkerId)
        let smoothed = PathSmoothing.smoothAndSnapPath(
            arena: arena,
            origin: draftZone,
            rawPoints: previewRawPath,
            side: .blue,
            orderCategory: bonker.orderCategory
        )
        return DeployedSquad(
            id: "draft-blue",
            side: .blue,
            turnNumber: deployment.turnIndex + 1,
            squadIndex: Deployment.squads(for: .blue, state: deployment).count + 1,
            bonkerId: selectedBonkerId,
            unitCount: bonker.baseSquadSize,
            tier: .one,
            deployZone: draftZone,
            waypoints: smoothed.waypoints,
            routedPath: smoothed.routedPath,
            pathLengthTiles: smoothed.pathLengthTiles,
            pathFollowPolicy: Deployment.defaultPathFollowPolicy,
            order: TroopOrders.defaultOrder(for: selectedBonkerId)
        )
    }

    var visibleSquads: [DeployedSquad] {
        deployment.deployedSquads.filter { squad in
            squad.side == .blue || revealedRedIds.contains(squad.id)
        }
    }

    init(matchSeed: String = "vertical-arena-demo", blueDeck: SquadTuple = BonkerRoster.defaultSquad) {
        self.matchSeed = matchSeed
        var draft = MapDraft.create(matchSeed: matchSeed)
        draft = MapDraft.lockInBlueHalf(draft, blueIndex: 0)
        let arena = draft.stitchedArena!
        self.deployment = Deployment.createRound1(
            arena: arena,
            matchSeed: matchSeed,
            blueDeck: blueDeck
        )
        self.selectedBonkerId = nil
    }

    init(matchSeed: String, arena: StitchedArena, blueDeck: SquadTuple, redDeck: SquadTuple? = nil) {
        self.matchSeed = matchSeed
        self.deployment = Deployment.createRound1(
            arena: arena,
            matchSeed: matchSeed,
            blueDeck: blueDeck,
            redDeck: redDeck
        )
        self.selectedBonkerId = nil
    }

    func selectBonker(_ id: BonkerId) {
        guard isBlueTurn, remainingBlueBonkers.contains(id) else { return }
        selectedBonkerId = id
        notify()
    }

    func tapDeployZone(_ zone: GridCoord) {
        guard isBlueTurn, selectedBonkerId != nil else { return }
        guard availableBlueZones.contains(where: { $0.col == zone.col && $0.row == zone.row }) else { return }
        draftZone = zone
        draftPath = []
        liveStroke = []
        notify()
    }

    func beginPathDrag(at point: ArenaPoint) {
        guard isBlueTurn, draftZone != nil else { return }
        let origin = PathSmoothing.tileCenter(draftZone!)
        liveStroke = [origin]
        appendForwardStrokePoint(point)
        notify()
    }

    func continuePathDrag(at point: ArenaPoint) {
        guard isBlueTurn, draftZone != nil else { return }
        if let last = liveStroke.last, PathSmoothing.dist(last, point) < 0.16 {
            return
        }
        appendForwardStrokePoint(point)
        notify()
    }

    func endPathDrag() {
        guard isBlueTurn, draftZone != nil else { return }
        if liveStroke.count >= 2, PathSmoothing.computePolylineLength(liveStroke) >= 0.75 {
            draftPath = liveStroke
            if let preview = draftPreview, preview.routedPath.count < 2 || preview.pathLengthTiles < 0.75 {
                draftPath = []
            }
        }
        liveStroke = []
        notify()
    }

    @discardableResult
    func confirmDraft() -> Bool {
        guard isBlueTurn, let draftZone, let bonkerId = selectedBonkerId else { return false }
        let input = DeploySquadInput(
            side: .blue,
            bonkerId: bonkerId,
            deployZone: draftZone,
            rawPath: draftPath,
            order: TroopOrders.defaultOrder(for: bonkerId)
        )
        do {
            deployment = try Deployment.commit(deployment, input: input)
        } catch {
            return false
        }
        self.draftZone = nil
        draftPath = []
        liveStroke = []
        selectedBonkerId = nil
        notify()
        applyOpponentIfNeeded()
        return true
    }

    func applyOpponentIfNeeded() {
        guard deployment.phase == .deploying, deployment.activeSide == .red else {
            if deployment.phase == .readyForCombat {
                revealAllRed()
            }
            return
        }
        do {
            deployment = try DeploymentAi.applyOpponentTurn(deployment)
            if let latest = Deployment.squads(for: .red, state: deployment).last {
                revealedRedIds.insert(latest.id)
            }
            selectedBonkerId = nil
            if deployment.phase == .readyForCombat {
                revealAllRed()
            }
            notify()
        } catch {
            notify()
        }
    }

    func pathOpacity(for squad: DeployedSquad, isDraft: Bool) -> CGFloat {
        if playPhase == .combat { return isDraft ? 0.28 : 0.26 }
        if isDraft { return 0.98 }
        return 0.88
    }

    func shouldDrawPath(for squad: DeployedSquad) -> Bool {
        if squad.side == .blue { return true }
        return revealedRedIds.contains(squad.id)
    }

    private var previewRawPath: [ArenaPoint] {
        if liveStroke.count >= 2 { return liveStroke }
        return draftPath
    }

    /// Keep path strokes heading toward the enemy half so a backward jitter cannot lock the heading.
    private func appendForwardStrokePoint(_ point: ArenaPoint) {
        guard let draftZone else { return }
        let origin = PathSmoothing.tileCenter(draftZone)
        if point.row > origin.row + 0.28 { return }
        liveStroke.append(point)
    }

    private func revealAllRed() {
        for squad in Deployment.squads(for: .red, state: deployment) {
            revealedRedIds.insert(squad.id)
        }
    }

    private func notify() {
        onChange?()
    }
}
