import Combine
import Foundation
import QuartzCore
import UIKit

enum PlayNowPhase: Equatable {
    case deck
    case mapDraft
    case deploying
    case versusHandoff
    case combat
    case roundResult
    case escalation
    case matchSummary
}

/// Drives the guest Play Now vs-AI loop: deck → map draft → Round 1 deploy → combat → result → summary.
@MainActor
final class PlayNowFlow: ObservableObject {
    @Published private(set) var phase: PlayNowPhase = .deck
    @Published var selectedDeck: [BonkerId]
    @Published private(set) var matchSeed: String
    @Published private(set) var draft: MapDraftState
    @Published var previewBlueIndex: Int = 0
    @Published private(set) var board: ArenaBoardModel?
    @Published private(set) var match: MatchState?
    @Published private(set) var combatRevision: Int = 0
    @Published var paused = false
    @Published var speed: Int = 1
    @Published private(set) var versusKicker = "ROUND 1"
    @Published private(set) var summaryIsStub = false
    @Published private(set) var selectedEscalationSquadId: String?
    @Published private(set) var highlightedOfferId: String?
    @Published private(set) var placingOfferId: String?
    @Published var placingOrder: TroopOrderId = .neutral
    @Published private(set) var placingDeployZone: GridCoord?
    @Published private(set) var placingPath: [ArenaPoint] = []
    @Published private(set) var escalationLiveStroke: [ArenaPoint] = []
    @Published private(set) var escalationToast: String?
    @Published private(set) var escalationRevision: Int = 0

    private(set) var combatSim: CombatSimState?
    private var displayLink: CADisplayLink?
    private var lastTickTime: CFTimeInterval = 0
    private var accumulator: Double = 0
    private var versusTask: Task<Void, Never>?
    private var resignObserver: NSObjectProtocol?

    var readyDeck: SquadTuple? {
        guard selectedDeck.count == 4 else { return nil }
        return SquadTuple(selectedDeck)
    }

    var remainingDeckPicks: Int { max(0, 4 - selectedDeck.count) }

    var blueHalfOptions: [MapHalf] { draft.blueOptions }

    var combatRemainingSec: Int {
        guard let sim = combatSim else { return Int(CombatSim.defaultRoundDurationSec) }
        return max(0, Int(ceil(sim.maxDurationSec - sim.elapsedSec)))
    }

    var combatProgress: Double {
        guard let sim = combatSim, sim.maxDurationSec > 0 else { return 0 }
        return min(1, max(0, sim.elapsedSec / sim.maxDurationSec))
    }

    var blueAlive: Int { combatSim?.units.filter { $0.side == .blue && $0.alive }.count ?? 0 }
    var redAlive: Int { combatSim?.units.filter { $0.side == .red && $0.alive }.count ?? 0 }
    var blueTotal: Int { combatSim?.units.filter { $0.side == .blue }.count ?? 0 }
    var redTotal: Int { combatSim?.units.filter { $0.side == .red }.count ?? 0 }

    var interpolationAlpha: Double {
        min(1, accumulator / CombatSim.fixedDt)
    }

    var escalationStageMode: EscalationStageMode {
        guard let match, match.phase == .escalationDraft else { return .ready }
        if !match.pendingDeployPointChoices.isEmpty { return .chooseDeployPoint }
        if match.bluePicksRemaining <= 0 { return .ready }
        if placingOffer != nil { return .placeNewTroop }
        return .chooseCard
    }

    var placingOffer: ChaosOffer? {
        guard let placingOfferId else { return nil }
        return match?.blueOffers.first(where: { $0.id == placingOfferId })
    }

    var selectedEscalationSquad: MatchSquad? {
        guard let selectedEscalationSquadId else { return nil }
        return match?.squads.first(where: { $0.id == selectedEscalationSquadId && $0.side == .blue })
    }

    var escalationCallout: String? {
        guard phase == .escalation, let match else { return nil }
        switch escalationStageMode {
        case .chooseDeployPoint:
            return "Tap a numbered gold ring, or claim a spot below."
        case .placeNewTroop:
            if let offer = placingOffer {
                let name = BonkerRoster.definition(for: offer.bonkerId).name
                return placingDeployZone == nil
                    ? "Tap a Blue ring to drop \(name)."
                    : "Drag on the map to bend \(name)'s arrow."
            }
            return nil
        case .chooseCard, .ready:
            if let squad = selectedEscalationSquad {
                let name = BonkerRoster.definition(for: squad.bonkerId).name
                return "Dragging redraws \(name) ×\(squad.unitCount)'s arrow for free."
            }
            if let offer = highlightedOffer {
                return offer.kind == .newTroop
                    ? "Tap again to place \(BonkerRoster.definition(for: offer.bonkerId).name)."
                    : "Highlighted spots show the change. Tap the card again to confirm."
            }
            return "Tap a card to preview it. Tap again to confirm."
        }
    }

    var escalationViewState: ArenaEscalationViewState? {
        guard phase == .escalation, let match else { return nil }
        let squads = match.squads.map { $0.asDeployedSquad() }
        let placingZones: [GridCoord]
        if escalationStageMode == .placeNewTroop {
            placingZones = Escalation.allDeployZones(
                arena: match.arena,
                customZones: match.customBlueDeployZones,
                side: .blue
            )
        } else {
            placingZones = []
        }
        let interaction: EscalationArenaInteraction
        switch escalationStageMode {
        case .chooseDeployPoint:
            interaction = .pickDeployPoint
        case .placeNewTroop:
            interaction = .placeNewTroop
        case .chooseCard, .ready:
            interaction = selectedEscalationSquadId == nil ? .none : .tweakPath
        }
        return ArenaEscalationViewState(
            arena: match.arena,
            squads: squads,
            customBlueZones: match.customBlueDeployZones,
            customRedZones: match.customRedDeployZones,
            selectedSquadId: selectedEscalationSquadId,
            highlightedSquadIds: highlightedEscalationSquadIds,
            draftPreview: placingDraftPreview,
            placingZones: placingZones,
            candidatePoints: match.pendingDeployPointChoices,
            interaction: interaction,
            stageMode: escalationStageMode
        )
    }

    private var highlightedEscalationSquadIds: Set<String> {
        if let selectedEscalationSquadId {
            return [selectedEscalationSquadId]
        }
        if let offer = highlightedOffer, offer.kind != .newTroop, let match {
            return Set(match.squads.filter { $0.side == .blue && $0.bonkerId == offer.bonkerId }.map(\.id))
        }
        return []
    }

    var highlightedOffer: ChaosOffer? {
        guard let highlightedOfferId else { return nil }
        return match?.blueOffers.first(where: { $0.id == highlightedOfferId })
    }

    private var placingDraftPreview: DeployedSquad? {
        guard let offer = placingOffer, let zone = placingDeployZone, let match else { return nil }
        let bonker = BonkerRoster.definition(for: offer.bonkerId)
        let raw = escalationLiveStroke.count >= 2 ? escalationLiveStroke : placingPath
        let smoothed = PathSmoothing.smoothAndSnapPath(
            arena: match.arena,
            origin: zone,
            rawPoints: raw,
            side: .blue,
            orderCategory: bonker.orderCategory
        )
        let blueCount = match.squads.filter { $0.side == .blue }.count
        return DeployedSquad(
            id: "draft-blue",
            side: .blue,
            turnNumber: match.round,
            squadIndex: blueCount + 1,
            bonkerId: offer.bonkerId,
            unitCount: bonker.baseSquadSize,
            tier: offer.grantTier ?? match.blueTroopTiers[offer.bonkerId] ?? .one,
            deployZone: zone,
            waypoints: smoothed.waypoints,
            routedPath: smoothed.routedPath,
            pathLengthTiles: smoothed.pathLengthTiles,
            pathFollowPolicy: Deployment.defaultPathFollowPolicy,
            order: placingOrder
        )
    }

    init(matchSeed: String? = nil, initialDeck: [BonkerId] = BonkerRoster.defaultSquad.ids) {
        let seed = matchSeed ?? MatchSeedFormat.format(Int(Date().timeIntervalSince1970) % 899_999)
        self.matchSeed = seed
        self.selectedDeck = initialDeck
        self.draft = MapDraft.create(matchSeed: seed)
        resignObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.willResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.paused = true
            }
        }
    }

    deinit {
        if let resignObserver {
            NotificationCenter.default.removeObserver(resignObserver)
        }
    }

    func toggleDeckMember(_ id: BonkerId) {
        if let index = selectedDeck.firstIndex(of: id) {
            selectedDeck.remove(at: index)
            return
        }
        guard selectedDeck.count < 4 else { return }
        selectedDeck.append(id)
    }

    func confirmDeck() {
        guard readyDeck != nil else { return }
        phase = .mapDraft
    }

    func previewBlueHalf(_ index: Int) {
        guard (0..<3).contains(index) else { return }
        previewBlueIndex = index
    }

    func lockArena() {
        guard let blueDeck = readyDeck else { return }
        draft = MapDraft.lockInBlueHalf(draft, blueIndex: previewBlueIndex)
        guard let arena = draft.stitchedArena else { return }
        let nextBoard = ArenaBoardModel(
            matchSeed: matchSeed,
            arena: arena,
            blueDeck: blueDeck,
            redDeck: Deployment.generateOpponentDeck(matchSeed: matchSeed)
        )
        nextBoard.onChange = { [weak self] in
            self?.handleBoardChange()
        }
        board = nextBoard
        phase = .deploying
    }

    func skipVersusHandoff() {
        versusTask?.cancel()
        if match == nil, board?.deployment.phase == .readyForCombat {
            startVersusHandoff()
            versusTask?.cancel()
        }
        beginCombatRound()
    }

    func togglePause() {
        paused.toggle()
    }

    func toggleSpeed() {
        speed = speed == 1 ? 2 : 1
    }

    func continueFromRoundResult() {
        guard let match else { return }
        if match.phase == .matchEnd {
            summaryIsStub = false
            phase = .matchSummary
            stopCombatClock()
            return
        }
        beginEscalationDraft()
    }

    func beginEscalationDraft() {
        guard var match, match.phase == .roundResult || match.phase == .escalationDraft else {
            finishToSummaryStub()
            return
        }
        do {
            if match.phase == .roundResult {
                match = try MatchFsm.advanceToNextRoundEscalation(match)
            }
            self.match = match
            resetEscalationUi()
            phase = .escalation
            bumpEscalation()
        } catch {
            finishToSummaryStub()
        }
    }

    func selectNewDeployPoint(optionId: String) {
        guard var match else { return }
        do {
            match = try MatchFsm.commitBlueNewDeployPoint(match, optionId: optionId)
            self.match = match
            showEscalationToast("Spot claimed")
            bumpEscalation()
        } catch {
            showEscalationToast("Could not claim that spot")
        }
    }

    func chooseEscalationOffer(_ offer: ChaosOffer) {
        selectedEscalationSquadId = nil
        if highlightedOfferId != offer.id {
            highlightedOfferId = offer.id
            bumpEscalation()
            return
        }
        highlightedOfferId = nil
        if offer.kind == .newTroop {
            placingOfferId = offer.id
            placingOrder = TroopOrders.defaultOrder(for: offer.bonkerId)
            placingDeployZone = nil
            placingPath = []
            escalationLiveStroke = []
            bumpEscalation()
            return
        }
        commitEscalationPick(
            EscalationDraftSelection(offerId: offer.id, order: nil, deployZone: nil, rawPath: nil)
        )
    }

    func confirmHighlightedOffer() {
        guard let offer = highlightedOffer else { return }
        highlightedOfferId = nil
        if offer.kind == .newTroop {
            placingOfferId = offer.id
            placingOrder = TroopOrders.defaultOrder(for: offer.bonkerId)
            placingDeployZone = nil
            placingPath = []
            escalationLiveStroke = []
            bumpEscalation()
            return
        }
        commitEscalationPick(
            EscalationDraftSelection(offerId: offer.id, order: nil, deployZone: nil, rawPath: nil)
        )
    }

    func cancelNewTroopPlacement() {
        placingOfferId = nil
        placingDeployZone = nil
        placingPath = []
        escalationLiveStroke = []
        bumpEscalation()
    }

    func setPlacingOrder(_ order: TroopOrderId) {
        guard let offer = placingOffer, TroopOrders.isValid(bonkerId: offer.bonkerId, order: order) else { return }
        placingOrder = order
        bumpEscalation()
    }

    func confirmNewTroopDrop() {
        guard let offer = placingOffer, let zone = placingDeployZone else { return }
        GameAudio.shared.play(.squadDrop)
        GameHaptics.light()
        commitEscalationPick(
            EscalationDraftSelection(
                offerId: offer.id,
                order: placingOrder,
                deployZone: zone,
                rawPath: placingPath
            )
        )
    }

    func selectEscalationSquad(_ squadId: String?) {
        guard escalationStageMode == .chooseCard || escalationStageMode == .ready else { return }
        if let squadId, match?.squads.contains(where: { $0.id == squadId && $0.side == .blue }) == true {
            selectedEscalationSquadId = squadId
        } else {
            selectedEscalationSquadId = nil
        }
        bumpEscalation()
    }

    func clearEscalationSquadSelection() {
        selectedEscalationSquadId = nil
        bumpEscalation()
    }

    func tweakEscalationSquad(order: TroopOrderId? = nil, rawPath: [ArenaPoint]? = nil) {
        guard var match, let squadId = selectedEscalationSquadId else { return }
        match = MatchFsm.tweakBlueSquadTactics(match, squadId: squadId, order: order, rawPath: rawPath)
        self.match = match
        bumpEscalation()
    }

    func handleEscalationTap(at point: ArenaPoint) {
        guard phase == .escalation, let match else { return }
        let col = Int(floor(point.col))
        let row = Int(floor(point.row))
        switch escalationStageMode {
        case .chooseDeployPoint:
            if let option = match.pendingDeployPointChoices.first(where: { $0.coord.col == col && $0.coord.row == row }) {
                selectNewDeployPoint(optionId: option.id)
                return
            }
            if let nearest = nearestCoord(to: point, in: match.pendingDeployPointChoices.map(\.coord), maxDist: 1.15),
               let option = match.pendingDeployPointChoices.first(where: { $0.coord.col == nearest.col && $0.coord.row == nearest.row }) {
                selectNewDeployPoint(optionId: option.id)
            }
        case .placeNewTroop:
            let zones = Escalation.allDeployZones(
                arena: match.arena,
                customZones: match.customBlueDeployZones,
                side: .blue
            )
            if let zone = zones.first(where: { $0.col == col && $0.row == row }) ?? nearestCoord(to: point, in: zones, maxDist: 1.15) {
                placingDeployZone = zone
                placingPath = []
                escalationLiveStroke = []
                bumpEscalation()
            }
        case .chooseCard, .ready:
            if let squad = nearestBlueSquad(to: point) {
                selectEscalationSquad(squad.id)
            } else {
                selectEscalationSquad(nil)
            }
        }
    }

    func beginEscalationPathDrag(at point: ArenaPoint) {
        guard let origin = escalationPathOrigin else { return }
        escalationLiveStroke = [PathSmoothing.tileCenter(origin), point]
        bumpEscalation()
    }

    func continueEscalationPathDrag(at point: ArenaPoint) {
        guard escalationPathOrigin != nil else { return }
        if let last = escalationLiveStroke.last, PathSmoothing.dist(last, point) < 0.16 {
            return
        }
        escalationLiveStroke.append(point)
        bumpEscalation()
    }

    func endEscalationPathDrag() {
        let stroke = escalationLiveStroke
        escalationLiveStroke = []
        guard stroke.count >= 2, PathSmoothing.computePolylineLength(stroke) >= 0.75 else {
            bumpEscalation()
            return
        }
        if escalationStageMode == .placeNewTroop, placingDeployZone != nil {
            placingPath = stroke
        } else if selectedEscalationSquadId != nil {
            tweakEscalationSquad(rawPath: stroke)
            return
        }
        bumpEscalation()
    }

    var canDragEscalationPath: Bool {
        escalationPathOrigin != nil
    }

    func startEscalationCombat() {
        guard var match, match.phase == .escalationDraft else { return }
        match = MatchFsm.startNextCombatRound(match)
        guard match.phase == .combat else { return }
        self.match = match
        resetEscalationUi()
        versusKicker = "ROUND \(match.round)"
        phase = .versusHandoff
        scheduleVersusThenCombat()
    }

    /// Test harness: spend remaining Blue picks with the first legal offer, then start combat.
    func completeEscalationForHarness() throws {
        if phase == .roundResult {
            beginEscalationDraft()
        }
        guard var match, match.phase == .escalationDraft else {
            throw EngineError.invalidMatch("Escalation draft is not active")
        }
        match = try autoCompleteBlueEscalation(match)
        self.match = match
        startEscalationCombat()
    }

    func finishToSummaryStub() {
        stopCombatClock()
        versusTask?.cancel()
        if var match, match.rewards == nil {
            let winner: ArenaSide = match.blueWins > match.redWins ? .blue : match.redWins > match.blueWins ? .red : (match.lastOutcome?.winner ?? .blue)
            match.rewards = MatchFsm.computeRewards(
                winner: winner,
                blueWins: match.blueWins,
                redWins: match.redWins,
                roundsPlayed: match.round
            )
            match.phase = .matchEnd
            self.match = match
            summaryIsStub = true
        } else {
            summaryIsStub = match?.phase != .matchEnd
        }
        phase = .matchSummary
    }

    func playAgain() {
        stopCombatClock()
        versusTask?.cancel()
        let entropy = Int(Date().timeIntervalSince1970 * 1000) % 899_999
        matchSeed = MatchSeedFormat.format(entropy)
        draft = MapDraft.create(matchSeed: matchSeed)
        previewBlueIndex = 0
        board = nil
        match = nil
        combatSim = nil
        paused = false
        speed = 1
        summaryIsStub = false
        versusKicker = "ROUND 1"
        resetEscalationUi()
        phase = .deck
    }

    /// Deterministic harness: lock default deck, pick Blue half 0, deploy first open rings, skip VS.
    func runHarnessThroughDeploy(bluePick: Int = 0) throws {
        selectedDeck = BonkerRoster.defaultSquad.ids
        confirmDeck()
        previewBlueHalf(bluePick)
        lockArena()
        try autoDeployRound1()
        skipVersusHandoff()
    }

    func autoDeployRound1() throws {
        guard let board else {
            throw EngineError.invalidMatch("Round 1 board is missing")
        }
        var safety = 0
        while board.deployment.phase == .deploying, safety < 8 {
            safety += 1
            guard board.isBlueTurn else { break }
            guard let zone = board.availableBlueZones.first else {
                throw EngineError.invalidMatch("No Blue deploy zone left")
            }
            guard let bonker = board.deployHand.first ?? board.remainingBlueBonkers.first else {
                throw EngineError.invalidMatch("No Blue Bonker left to deploy")
            }
            board.selectBonker(bonker)
            board.tapDeployZone(zone)
            if !board.confirmDraft() {
                throw EngineError.invalidMatch("Blue deploy confirm failed")
            }
        }
        guard board.deployment.phase == .readyForCombat else {
            throw EngineError.invalidMatch("Round 1 did not reach combat")
        }
        if phase == .deploying {
            startVersusHandoff()
        }
    }

    /// QA harness: play a full vs-AI match through deploy, combat, and escalation.
    func runFullMatchForHarness() throws {
        try runHarnessThroughDeploy(bluePick: 0)
        var guardRounds = 0
        while phase != .matchSummary, guardRounds < 64 {
            guardRounds += 1
            switch phase {
            case .versusHandoff:
                skipVersusHandoff()
            case .combat:
                runCombatToCompletionForHarness()
            case .roundResult:
                continueFromRoundResult()
            case .escalation:
                try completeEscalationForHarness()
            case .deck, .mapDraft, .deploying, .matchSummary:
                return
            }
        }
    }

    func runCombatToCompletionForHarness() {
        stopCombatClock()
        guard let sim = combatSim else { return }
        let maxSteps = Int(ceil((sim.maxDurationSec + 2) / CombatSim.fixedDt))
        var i = 0
        while i < maxSteps && sim.outcome == nil {
            CombatSim.step(sim, dt: CombatSim.fixedDt)
            i += 1
        }
        combatRevision += 1
        finishCombatIfNeeded()
    }

    func stepCombatTicksForHarness(_ count: Int) {
        guard let sim = combatSim else { return }
        for _ in 0..<count where sim.outcome == nil {
            CombatSim.step(sim, dt: CombatSim.fixedDt)
        }
        combatRevision += 1
        objectWillChange.send()
    }

    private func handleBoardChange() {
        objectWillChange.send()
        guard phase == .deploying, board?.deployment.phase == .readyForCombat else { return }
        startVersusHandoff()
    }

    private func startVersusHandoff() {
        guard phase == .deploying, let board, let arena = draft.stitchedArena else { return }
        match = MatchFsm.createFromRound1(
            matchSeed: matchSeed,
            arena: arena,
            blueDeck: board.deployment.blueDeck,
            redDeck: board.deployment.redDeck,
            round1Squads: board.deployment.deployedSquads
        )
        versusKicker = "ROUND 1"
        phase = .versusHandoff
        scheduleVersusThenCombat()
    }

    private func scheduleVersusThenCombat() {
        versusTask?.cancel()
        versusTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_700_000_000)
            guard !Task.isCancelled else { return }
            self?.beginCombatRound()
        }
    }

    private func beginCombatRound() {
        guard let match, match.phase == .combat else { return }
        combatSim = CombatSim.create(
            CreateCombatSimOptions(
                arena: match.arena,
                squads: match.squads,
                seed: match.matchSeed,
                round: match.round,
                isSuddenDeath: match.round >= 9
            )
        )
        paused = false
        accumulator = 0
        lastTickTime = 0
        combatRevision += 1
        phase = .combat
        GameAudio.shared.setStage(.battle)
        GameHaptics.light()
        startCombatClock()
    }

    private func startCombatClock() {
        stopCombatClock()
        let link = CADisplayLink(target: DisplayLinkProxy { [weak self] link in
            self?.tick(link)
        }, selector: #selector(DisplayLinkProxy.step(_:)))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    private func stopCombatClock() {
        displayLink?.invalidate()
        displayLink = nil
        lastTickTime = 0
    }

    private func tick(_ link: CADisplayLink) {
        guard phase == .combat, let sim = combatSim else { return }
        if lastTickTime == 0 {
            lastTickTime = link.timestamp
            return
        }
        let rawDt = min(0.1, link.timestamp - lastTickTime)
        lastTickTime = link.timestamp
        if paused { return }

        accumulator += rawDt * Double(speed)
        var safety = 0
        while accumulator >= CombatSim.fixedDt, safety < 4, sim.outcome == nil {
            CombatSim.step(sim, dt: CombatSim.fixedDt)
            for cue in sim.recentAudioCues {
                GameAudio.shared.playCombat(cue)
            }
            accumulator -= CombatSim.fixedDt
            safety += 1
        }
        combatRevision += 1
        if sim.outcome != nil {
            finishCombatIfNeeded()
        }
    }

    private func finishCombatIfNeeded() {
        guard let match, match.phase == .combat, let outcome = combatSim?.outcome else { return }
        stopCombatClock()
        self.match = MatchFsm.recordCombatRoundResult(match, outcome: outcome)
        let blueWon = outcome.winner == .blue
        GameAudio.shared.play(.roundResult(won: blueWon))
        if blueWon {
            GameHaptics.light()
        }
        phase = self.match?.phase == .matchEnd ? .matchSummary : .roundResult
        if self.match?.phase == .matchEnd {
            summaryIsStub = false
        }
        combatRevision += 1
    }

    private func autoCompleteBlueEscalation(_ state: MatchState) throws -> MatchState {
        var match = state
        if let firstPoint = match.pendingDeployPointChoices.first {
            match = try MatchFsm.commitBlueNewDeployPoint(match, coord: firstPoint.coord)
        }
        while match.bluePicksRemaining > 0 {
            let offer = match.blueOffers[0]
            let zones = Escalation.allDeployZones(
                arena: match.arena,
                customZones: match.customBlueDeployZones,
                side: .blue
            )
            let order: TroopOrderId = BonkerRoster.definition(for: offer.bonkerId).orderCategory == .ranged ? .steady : .neutral
            match = try MatchFsm.commitBlueEscalationPick(
                match,
                selection: EscalationDraftSelection(
                    offerId: offer.id,
                    order: offer.kind == .newTroop ? order : nil,
                    deployZone: offer.kind == .newTroop ? zones.first : nil,
                    rawPath: offer.kind == .newTroop ? [] : nil
                )
            )
        }
        return match
    }

    private var escalationPathOrigin: GridCoord? {
        if escalationStageMode == .placeNewTroop {
            return placingDeployZone
        }
        if (escalationStageMode == .chooseCard || escalationStageMode == .ready),
           let squad = selectedEscalationSquad {
            return squad.deployZone
        }
        return nil
    }

    private func commitEscalationPick(_ selection: EscalationDraftSelection) {
        guard var match else { return }
        do {
            match = try MatchFsm.commitBlueEscalationPick(match, selection: selection)
            self.match = match
            placingOfferId = nil
            highlightedOfferId = nil
            placingDeployZone = nil
            placingPath = []
            escalationLiveStroke = []
            selectedEscalationSquadId = nil
            if let summary = match.recentBlueEscalations.last {
                showEscalationToast(summary.detail)
            }
            bumpEscalation()
        } catch {
            showEscalationToast("That upgrade could not be applied")
        }
    }

    private func resetEscalationUi() {
        selectedEscalationSquadId = nil
        highlightedOfferId = nil
        placingOfferId = nil
        placingDeployZone = nil
        placingPath = []
        escalationLiveStroke = []
        escalationToast = nil
    }

    private func bumpEscalation() {
        escalationRevision += 1
        objectWillChange.send()
    }

    private func showEscalationToast(_ text: String) {
        escalationToast = text
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            guard let self, self.escalationToast == text else { return }
            self.escalationToast = nil
        }
    }

    private func nearestCoord(to point: ArenaPoint, in coords: [GridCoord], maxDist: Double) -> GridCoord? {
        var best: GridCoord?
        var bestDist = maxDist
        for coord in coords {
            let dist = hypot(Double(coord.col) + 0.5 - point.col, Double(coord.row) + 0.5 - point.row)
            if dist < bestDist {
                bestDist = dist
                best = coord
            }
        }
        return best
    }

    private func nearestBlueSquad(to point: ArenaPoint) -> MatchSquad? {
        guard let match else { return nil }
        var best: MatchSquad?
        var bestDist = 1.2
        for squad in match.squads where squad.side == .blue {
            let dist = hypot(
                Double(squad.deployZone.col) + 0.5 - point.col,
                Double(squad.deployZone.row) + 0.5 - point.row
            )
            if dist < bestDist {
                bestDist = dist
                best = squad
            }
        }
        return best
    }
}

private final class DisplayLinkProxy: NSObject {
    let handler: (CADisplayLink) -> Void

    init(_ handler: @escaping (CADisplayLink) -> Void) {
        self.handler = handler
    }

    @objc func step(_ link: CADisplayLink) {
        handler(link)
    }
}
