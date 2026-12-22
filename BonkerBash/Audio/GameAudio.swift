import AVFoundation
import Foundation
import UIKit

/// Native procedural audio. Silent until the first tap unlocks the session.
/// Honors the guest sound setting, the silent switch (ambient category), and backgrounding.
@MainActor
final class GameAudio {
    static let shared = GameAudio()

    static let duckGain: Float = 0.68
    static let duckRecover: TimeInterval = 0.36

    private(set) var soundEnabled = true
    private(set) var unlocked = false
    private(set) var requestedStage: AudioSynth.MusicStage?
    private(set) var lastPlayedSfx: AudioSynth.Sfx?

    private let engine = AVAudioEngine()
    private let musicNode = AVAudioPlayerNode()
    private var sfxNodes: [AVAudioPlayerNode] = []
    private var sfxCursor = 0
    private var format: AVAudioFormat?
    private var musicBuffers: [AudioSynth.MusicStage: AVAudioPCMBuffer] = [:]
    private var sfxBuffers: [String: AVAudioPCMBuffer] = [:]
    private var playingStage: AudioSynth.MusicStage?
    private var backgrounded = false
    private var observers: [NSObjectProtocol] = []
    private var duckTask: Task<Void, Never>?
    private let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    private init() {
        observers.append(NotificationCenter.default.addObserver(
            forName: UIApplication.willResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.pauseForBackground() }
        })
        observers.append(NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.resumeFromBackground() }
        })
        observers.append(NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            Task { @MainActor in self?.handleInterruption(note) }
        })
    }

    func configure(soundEnabled: Bool) {
        self.soundEnabled = soundEnabled
        if !soundEnabled {
            stopMusic()
        } else if unlocked, !backgrounded {
            startRequestedMusic()
        }
    }

    func setSoundEnabled(_ enabled: Bool) {
        configure(soundEnabled: enabled)
        if enabled {
            unlock()
        }
    }

    /// Call from the first user gesture. Safe to call repeatedly.
    func unlock() {
        guard !isTesting else { return }
        unlocked = true
        guard soundEnabled, !backgrounded else { return }
        startEngineIfNeeded()
        startRequestedMusic()
    }

    func setStage(_ stage: AudioSynth.MusicStage?) {
        requestedStage = stage
        guard unlocked, soundEnabled, !backgrounded else {
            if stage == nil || !soundEnabled { stopMusic() }
            return
        }
        startEngineIfNeeded()
        startRequestedMusic()
    }

    func play(_ cue: AudioSynth.Sfx) {
        lastPlayedSfx = cue
        guard !isTesting else { return }
        unlock()
        guard soundEnabled, !backgrounded, engine.isRunning else { return }
        guard let buffer = sfxBuffer(for: cue) else { return }
        let node = nextSfxNode()
        node.stop()
        node.scheduleBuffer(buffer, at: nil, options: [])
        node.play()
        if case .combat = cue {
            duckMusic()
        } else if case .roundResult = cue {
            duckMusic()
        }
    }

    func playCombat(_ cue: CombatAudioCue) {
        play(.combat(cue))
    }

    func pauseForBackground() {
        backgrounded = true
        stopMusic()
        if engine.isRunning {
            engine.pause()
        }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func resumeFromBackground() {
        backgrounded = false
        guard unlocked, soundEnabled else { return }
        startEngineIfNeeded()
        startRequestedMusic()
    }

    // MARK: - Engine

    private func startEngineIfNeeded() {
        #if targetEnvironment(simulator)
        // Simulator RemoteIO can abort the process on RPC timeout; keep gameplay tappable.
        return
        #endif
        if format == nil {
            format = AVAudioFormat(standardFormatWithSampleRate: AudioSynth.sampleRate, channels: 1)
        }
        guard let format else { return }

        if sfxNodes.isEmpty {
            engine.attach(musicNode)
            engine.connect(musicNode, to: engine.mainMixerNode, format: format)
            for _ in 0..<6 {
                let node = AVAudioPlayerNode()
                engine.attach(node)
                engine.connect(node, to: engine.mainMixerNode, format: format)
                sfxNodes.append(node)
            }
            engine.mainMixerNode.outputVolume = 0.9
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
            if !engine.isRunning {
                try engine.start()
            }
        } catch {
            // Audio is best-effort; gameplay continues if the session cannot start.
        }
    }

    private func startRequestedMusic() {
        guard let stage = requestedStage else {
            stopMusic()
            return
        }
        guard playingStage != stage || !musicNode.isPlaying else { return }
        guard let buffer = musicBuffer(for: stage) else { return }
        musicNode.stop()
        musicNode.volume = 1
        musicNode.scheduleBuffer(buffer, at: nil, options: .loops)
        musicNode.play()
        playingStage = stage
    }

    private func stopMusic() {
        duckTask?.cancel()
        musicNode.stop()
        playingStage = nil
    }

    private func duckMusic() {
        guard musicNode.isPlaying else { return }
        musicNode.volume = Self.duckGain
        duckTask?.cancel()
        duckTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(Self.duckRecover * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self.musicNode.volume = 1
        }
    }

    private func musicBuffer(for stage: AudioSynth.MusicStage) -> AVAudioPCMBuffer? {
        if let cached = musicBuffers[stage] { return cached }
        let buffer = makeBuffer(AudioSynth.musicLoop(stage))
        musicBuffers[stage] = buffer
        return buffer
    }

    private func sfxBuffer(for cue: AudioSynth.Sfx) -> AVAudioPCMBuffer? {
        let key = sfxKey(cue)
        if let cached = sfxBuffers[key] { return cached }
        let buffer = makeBuffer(AudioSynth.sfx(cue))
        sfxBuffers[key] = buffer
        return buffer
    }

    private func sfxKey(_ cue: AudioSynth.Sfx) -> String {
        switch cue {
        case .pop: return "pop"
        case .confirm: return "confirm"
        case .seamLock: return "seam"
        case .squadDrop: return "drop"
        case .enemyDeploy: return "enemy"
        case .combat(let combat): return "combat-\(combat.rawValue)"
        case .roundResult(let won): return won ? "win" : "loss"
        }
    }

    private func makeBuffer(_ samples: [Float]) -> AVAudioPCMBuffer? {
        guard let format, !samples.isEmpty else { return nil }
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)) else {
            return nil
        }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { src in
            guard let dest = buffer.floatChannelData?[0], let base = src.baseAddress else { return }
            dest.update(from: base, count: samples.count)
        }
        return buffer
    }

    private func nextSfxNode() -> AVAudioPlayerNode {
        let node = sfxNodes[sfxCursor % sfxNodes.count]
        sfxCursor += 1
        return node
    }

    private func handleInterruption(_ note: Notification) {
        let typeValue = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
        let type = typeValue.flatMap(AVAudioSession.InterruptionType.init(rawValue:))
        if type == .began {
            pauseForBackground()
        } else if type == .ended {
            resumeFromBackground()
        }
    }
}

enum GameHaptics {
    /// Light tap used for deploy confirm, battle start, and a Blue round win.
    static func light() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.prepare()
        generator.impactOccurred()
    }
}

enum MatchMusic {
    static func stage(
        phase: PlayNowPhase,
        roundWinner: ArenaSide?,
        matchWinner: ArenaSide?
    ) -> AudioSynth.MusicStage {
        switch phase {
        case .deck, .mapDraft, .deploying, .escalation:
            return .plan
        case .versusHandoff, .combat:
            return .battle
        case .roundResult:
            return roundWinner == .blue ? .victory : .defeat
        case .matchSummary:
            return matchWinner == .blue ? .victory : .defeat
        }
    }
}
