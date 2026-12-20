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
    case escalationPlaceholder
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
        phase = .escalationPlaceholder
    }

    /// Placeholder until a later PR ships escalation cards. Auto-applies legal AI + first Blue offers.
    func continueFromEscalationPlaceholder() {
        guard var match, match.phase == .roundResult || match.phase == .escalationDraft else {
            finishToSummaryStub()
            return
        }
        do {
            if match.phase == .roundResult {
                match = try MatchFsm.advanceToNextRoundEscalation(match)
            }
            match = try autoCompleteBlueEscalation(match)
            match = MatchFsm.startNextCombatRound(match)
            self.match = match
            versusKicker = "ROUND \(match.round)"
            phase = .versusHandoff
            scheduleVersusThenCombat()
        } catch {
            finishToSummaryStub()
        }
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
            accumulator -= CombatSim.fixedDt
            safety += 1
        }
        combatRevision += 1
        objectWillChange.send()
        if sim.outcome != nil {
            finishCombatIfNeeded()
        }
    }

    private func finishCombatIfNeeded() {
        guard let match, match.phase == .combat, let outcome = combatSim?.outcome else { return }
        stopCombatClock()
        self.match = MatchFsm.recordCombatRoundResult(match, outcome: outcome)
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
