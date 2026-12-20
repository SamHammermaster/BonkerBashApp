import Foundation

/// Procedural PCM matching the web beds in `music.ts` and cues in `sfx.ts`.
/// No sample files. Buffers are mono float at `sampleRate`.
enum AudioSynth {
    static let sampleRate: Double = 22_050

    enum MusicStage: String, CaseIterable {
        case menu
        case plan
        case battle
        case victory
        case defeat
    }

    enum Sfx: Equatable {
        case pop
        case confirm
        case seamLock
        case squadDrop
        case enemyDeploy
        case combat(CombatAudioCue)
        case roundResult(won: Bool)
    }

    static func musicLoop(_ stage: MusicStage) -> [Float] {
        let pattern = pattern(for: stage)
        let stepDur = 60.0 / pattern.bpm / 2.0
        let steps = pattern.lead.count
        let total = Int((Double(steps) * stepDur * sampleRate).rounded())
        var mix = [Float](repeating: 0, count: max(total, 1))

        for step in 0..<steps {
            let start = Int((Double(step) * stepDur * sampleRate).rounded())
            let lead = pattern.lead[step]
            if lead > 0 {
                addTone(&mix, at: start, midi: lead, duration: pattern.leadDur, gain: pattern.leadGain, wave: pattern.leadWave)
            }
            let bass = pattern.bass[step]
            if bass > 0 {
                addTone(&mix, at: start, midi: bass, duration: pattern.bassDur, gain: pattern.bassGain, wave: .sine)
                if pattern.bassDouble {
                    addTone(&mix, at: start, midi: bass - 12, duration: pattern.bassDur * 0.9, gain: pattern.bassGain * 0.55, wave: .triangle)
                }
            }
            if let chord = pattern.chords[step] {
                for note in chord {
                    addTone(&mix, at: start, midi: note, duration: pattern.chordDur, gain: pattern.chordGain, wave: .sine)
                }
            }
            if pattern.kick[step] {
                addKick(&mix, at: start, gain: pattern.kickGain)
            }
            if pattern.snare[step] {
                addSnare(&mix, at: start, gain: pattern.snareGain)
            }
            if pattern.hat[step] {
                addHat(&mix, at: start, gain: pattern.hatGain)
            }
        }

        applyLowpass(&mix, cutoff: pattern.brightness)
        scale(&mix, by: Float(pattern.level))
        fadeEdges(&mix, frames: Int(sampleRate * 0.012))
        return mix
    }

    static func sfx(_ cue: Sfx) -> [Float] {
        switch cue {
        case .pop:
            return sweep(from: 420, to: 760, duration: 0.08, gain: 0.09, wave: .sine)
        case .confirm:
            return arpeggio([523.25, 659.25, 783.99], step: 0.055, noteDur: 0.12, gain: 0.09, wave: .triangle)
        case .seamLock:
            var thud = sweep(from: 160, to: 52, duration: 0.22, gain: 0.14, wave: .saw)
            let chime = delayed(arpeggio([440, 659.25, 880, 1174.66], step: 0.04, noteDur: 0.18, gain: 0.075, wave: .triangle), by: 0.05)
            mixIn(&thud, chime)
            return thud
        case .squadDrop:
            return sweep(from: 280, to: 520, duration: 0.13, gain: 0.14, wave: .triangle)
        case .enemyDeploy:
            return arpeggio([392, 311.13], step: 0.07, noteDur: 0.14, gain: 0.11, wave: .triangle)
        case .combat(let combat):
            return combatCue(combat)
        case .roundResult(let won):
            let notes: [Double] = won
                ? [523.25, 659.25, 783.99, 1046.5]
                : [392, 349.23, 311.13, 261.63]
            return arpeggio(notes, step: 0.09, noteDur: 0.22, gain: 0.1, wave: .triangle)
        }
    }

    static func peak(_ samples: [Float]) -> Float {
        samples.reduce(0) { max($0, abs($1)) }
    }

    // MARK: - Combat

    private static func combatCue(_ cue: CombatAudioCue) -> [Float] {
        switch cue {
        case .meleeHit:
            var mix = sweep(from: 210, to: 52, duration: 0.13, gain: 0.42, wave: .triangle)
            mixIn(&mix, sweep(from: 92, to: 40, duration: 0.15, gain: 0.34, wave: .sine))
            mixIn(&mix, noiseBurst(duration: 0.1, gain: 0.28, centerHz: 620, highpass: false))
            mixIn(&mix, delayed(sweep(from: 180, to: 140, duration: 0.16, gain: 0.16, wave: .triangle), by: 0.01))
            return mix
        case .shellShove:
            var mix = sweep(from: 140, to: 42, duration: 0.18, gain: 0.46, wave: .triangle)
            mixIn(&mix, sweep(from: 70, to: 36, duration: 0.2, gain: 0.36, wave: .sine))
            mixIn(&mix, noiseBurst(duration: 0.14, gain: 0.3, centerHz: 240, highpass: false))
            return mix
        case .spineFire:
            var mix = noiseBurst(duration: 0.12, gain: 0.26, centerHz: 2800, highpass: true)
            mixIn(&mix, sweep(from: 320, to: 140, duration: 0.08, gain: 0.22, wave: .square))
            mixIn(&mix, delayed(sweep(from: 220, to: 280, duration: 0.14, gain: 0.16, wave: .triangle), by: 0.02))
            return mix
        case .globSplat:
            var mix = noiseBurst(duration: 0.2, gain: 0.34, centerHz: 360, highpass: false)
            mixIn(&mix, sweep(from: 180, to: 48, duration: 0.18, gain: 0.32, wave: .sine))
            mixIn(&mix, sweep(from: 240, to: 70, duration: 0.16, gain: 0.16, wave: .triangle))
            return mix
        case .koPop:
            var mix = sweep(from: 160, to: 46, duration: 0.18, gain: 0.44, wave: .triangle)
            mixIn(&mix, noiseBurst(duration: 0.14, gain: 0.3, centerHz: 640, highpass: false))
            mixIn(&mix, delayed(sweep(from: 320, to: 760, duration: 0.14, gain: 0.16, wave: .sine), by: 0.02))
            mixIn(&mix, sweep(from: 248, to: 180, duration: 0.28, gain: 0.18, wave: .triangle))
            return mix
        }
    }

    // MARK: - Music patterns (web music.ts)

    private enum Wave {
        case sine, triangle, saw, square
    }

    private struct Pattern {
        var bpm: Double
        var lead: [Int]
        var bass: [Int]
        var kick: [Bool]
        var snare: [Bool]
        var hat: [Bool]
        var chords: [[Int]?]
        var leadGain: Double
        var leadDur: Double
        var leadWave: Wave
        var bassGain: Double
        var bassDur: Double
        var bassDouble: Bool
        var kickGain: Double
        var snareGain: Double
        var hatGain: Double
        var chordGain: Double
        var chordDur: Double
        var level: Double
        var brightness: Double
    }

    private static func pattern(for stage: MusicStage) -> Pattern {
        switch stage {
        case .menu:
            return Pattern(
                bpm: 92,
                lead: [67, 0, 71, 0, 74, 76, 74, 0, 79, 0, 76, 74, 71, 0, 67, 0],
                bass: [43, 0, 0, 43, 0, 0, 47, 0, 41, 0, 0, 43, 0, 0, 38, 0],
                kick: flags("1000001010000010"),
                snare: flags("0000000000000000"),
                hat: flags("0010010000100100"),
                chords: [[55, 59, 62], nil, nil, nil, nil, nil, nil, nil, [53, 57, 60], nil, nil, nil, nil, nil, [50, 55, 59], nil],
                leadGain: 0.11, leadDur: 0.38, leadWave: .triangle,
                bassGain: 0.12, bassDur: 0.5, bassDouble: false,
                kickGain: 0.16, snareGain: 0, hatGain: 0.035,
                chordGain: 0.045, chordDur: 0.9,
                level: 0.92, brightness: 2400
            )
        case .plan:
            return Pattern(
                bpm: 104,
                lead: [65, 0, 69, 72, 0, 69, 65, 0, 70, 0, 74, 72, 69, 0, 65, 0],
                bass: [41, 0, 41, 0, 46, 0, 48, 0, 46, 0, 41, 0, 43, 0, 41, 0],
                kick: flags("1001001010010010"),
                snare: flags("0000100000001000"),
                hat: flags("0101010101010101"),
                chords: [[53, 57, 60], nil, nil, nil, [58, 62, 65], nil, nil, nil, [57, 60, 64], nil, nil, nil, [53, 57, 60], nil, nil, nil],
                leadGain: 0.1, leadDur: 0.32, leadWave: .triangle,
                bassGain: 0.11, bassDur: 0.42, bassDouble: false,
                kickGain: 0.16, snareGain: 0.08, hatGain: 0.04,
                chordGain: 0.04, chordDur: 0.7,
                level: 0.88, brightness: 2100
            )
        case .battle:
            return Pattern(
                bpm: 128,
                lead: [74, 0, 78, 81, 78, 0, 76, 74, 81, 0, 83, 81, 78, 76, 74, 0],
                bass: [50, 0, 50, 0, 45, 0, 47, 0, 50, 0, 52, 0, 47, 0, 45, 47],
                kick: flags("1001100110011010"),
                snare: flags("0010001000100010"),
                hat: flags("0110101101011011"),
                chords: [[62, 66, 69], nil, nil, nil, [57, 62, 66], nil, nil, nil, [62, 67, 71], nil, nil, nil, [59, 64, 67], nil, nil, nil],
                leadGain: 0.13, leadDur: 0.26, leadWave: .saw,
                bassGain: 0.16, bassDur: 0.32, bassDouble: true,
                kickGain: 0.32, snareGain: 0.24, hatGain: 0.055,
                chordGain: 0.05, chordDur: 0.55,
                level: 1, brightness: 3600
            )
        case .victory:
            return Pattern(
                bpm: 112,
                lead: [72, 76, 79, 0, 84, 0, 79, 76, 84, 0, 88, 84, 79, 0, 76, 72],
                bass: [48, 0, 0, 48, 43, 0, 48, 0, 55, 0, 52, 0, 48, 0, 43, 0],
                kick: flags("1000101010001010"),
                snare: flags("0010001000100010"),
                hat: flags("0010010100100100"),
                chords: [[60, 64, 67], nil, nil, nil, [67, 71, 74], nil, nil, nil, [72, 76, 79], nil, nil, nil, [67, 72, 76], nil, nil, nil],
                leadGain: 0.12, leadDur: 0.34, leadWave: .triangle,
                bassGain: 0.13, bassDur: 0.4, bassDouble: false,
                kickGain: 0.2, snareGain: 0.16, hatGain: 0.04,
                chordGain: 0.05, chordDur: 0.8,
                level: 0.95, brightness: 3200
            )
        case .defeat:
            return Pattern(
                bpm: 74,
                lead: [69, 0, 0, 67, 0, 65, 0, 0, 64, 0, 0, 62, 0, 60, 0, 0],
                bass: [45, 0, 0, 0, 41, 0, 0, 0, 40, 0, 0, 0, 36, 0, 0, 0],
                kick: flags("1000000010000010"),
                snare: flags("0000000000000000"),
                hat: flags("0000001000000010"),
                chords: [[57, 60, 64], nil, nil, nil, nil, nil, nil, nil, [52, 57, 60], nil, nil, nil, nil, nil, [48, 52, 55], nil],
                leadGain: 0.08, leadDur: 0.5, leadWave: .sine,
                bassGain: 0.1, bassDur: 0.7, bassDouble: false,
                kickGain: 0.14, snareGain: 0, hatGain: 0.02,
                chordGain: 0.032, chordDur: 1.1,
                level: 0.8, brightness: 1100
            )
        }
    }

    private static func flags(_ bits: String) -> [Bool] {
        bits.map { $0 == "1" }
    }

    // MARK: - Oscillators

    private static func midiHz(_ midi: Int) -> Double {
        440.0 * pow(2.0, Double(midi - 69) / 12.0)
    }

    private static func addTone(
        _ mix: inout [Float],
        at start: Int,
        midi: Int,
        duration: Double,
        gain: Double,
        wave: Wave
    ) {
        let frames = max(1, Int(duration * sampleRate))
        let hz = midiHz(midi)
        for i in 0..<frames {
            let index = start + i
            guard index < mix.count else { break }
            let t = Double(i) / sampleRate
            let env = envelope(t: t, duration: duration, attack: 0.008)
            mix[index] += Float(osc(wave, hz: hz, t: t) * gain * env)
        }
    }

    private static func addKick(_ mix: inout [Float], at start: Int, gain: Double) {
        let duration = 0.16
        let frames = Int(duration * sampleRate)
        for i in 0..<frames {
            let index = start + i
            guard index < mix.count else { break }
            let t = Double(i) / sampleRate
            let hz = 172.0 * pow(46.0 / 172.0, t / 0.11)
            let env = envelope(t: t, duration: duration, attack: 0.002)
            mix[index] += Float(sin(2 * Double.pi * hz * t) * gain * env)
        }
        let clickFrames = Int(0.03 * sampleRate)
        var seed: UInt32 = 0xA341_316C
        for i in 0..<clickFrames {
            let index = start + i
            guard index < mix.count else { break }
            seed = seed &* 1_664_525 &+ 1_013_904_223
            let noise = Float(seed) / Float(UInt32.max) * 2 - 1
            let env = Float(1 - Double(i) / Double(clickFrames))
            mix[index] += noise * Float(gain) * 0.28 * env
        }
    }

    private static func addSnare(_ mix: inout [Float], at start: Int, gain: Double) {
        guard gain > 0 else { return }
        let noise = noiseBurst(duration: 0.14, gain: gain, centerHz: 1400, highpass: false)
        for i in 0..<noise.count {
            let index = start + i
            guard index < mix.count else { break }
            mix[index] += noise[i]
        }
        let body = sweep(from: 196, to: 110, duration: 0.1, gain: gain * 0.45, wave: .triangle)
        for i in 0..<body.count {
            let index = start + i
            guard index < mix.count else { break }
            mix[index] += body[i]
        }
    }

    private static func addHat(_ mix: inout [Float], at start: Int, gain: Double) {
        let noise = noiseBurst(duration: 0.04, gain: gain, centerHz: 5000, highpass: true)
        for i in 0..<noise.count {
            let index = start + i
            guard index < mix.count else { break }
            mix[index] += noise[i]
        }
    }

    private static func sweep(from: Double, to: Double, duration: Double, gain: Double, wave: Wave) -> [Float] {
        let frames = max(1, Int(duration * sampleRate))
        var out = [Float](repeating: 0, count: frames)
        for i in 0..<frames {
            let t = Double(i) / sampleRate
            let hz = from * pow(max(to, 40) / max(from, 40), min(1, t / duration))
            let env = envelope(t: t, duration: duration, attack: 0.004)
            out[i] = Float(osc(wave, hz: hz, t: t) * gain * env)
        }
        return out
    }

    private static func arpeggio(_ notes: [Double], step: Double, noteDur: Double, gain: Double, wave: Wave) -> [Float] {
        let total = step * Double(max(notes.count - 1, 0)) + noteDur
        var out = [Float](repeating: 0, count: max(1, Int(total * sampleRate)))
        for (idx, hz) in notes.enumerated() {
            let start = Int(Double(idx) * step * sampleRate)
            let note = sweep(from: hz, to: hz, duration: noteDur, gain: gain, wave: wave)
            for i in 0..<note.count {
                let index = start + i
                guard index < out.count else { break }
                out[index] += note[i]
            }
        }
        return out
    }

    private static func noiseBurst(duration: Double, gain: Double, centerHz: Double, highpass: Bool) -> [Float] {
        let frames = max(1, Int(duration * sampleRate))
        var out = [Float](repeating: 0, count: frames)
        var seed: UInt32 = 0x9E37_79B9
        var prev: Float = 0
        let rc = 1.0 / (2 * Double.pi * max(centerHz, 80))
        let dt = 1.0 / sampleRate
        let alpha = Float(dt / (rc + dt))
        for i in 0..<frames {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            let white = Float(seed) / Float(UInt32.max) * 2 - 1
            prev += alpha * (white - prev)
            let sample = highpass ? (white - prev) : prev
            let t = Double(i) / sampleRate
            let env = envelope(t: t, duration: duration, attack: 0.002)
            out[i] = sample * Float(gain) * Float(env)
        }
        return out
    }

    private static func osc(_ wave: Wave, hz: Double, t: Double) -> Double {
        let phase = (hz * t).truncatingRemainder(dividingBy: 1)
        switch wave {
        case .sine:
            return sin(2 * Double.pi * phase)
        case .triangle:
            return phase < 0.5 ? (phase * 4 - 1) : (3 - phase * 4)
        case .saw:
            return phase * 2 - 1
        case .square:
            return phase < 0.5 ? 1 : -1
        }
    }

    private static func envelope(t: Double, duration: Double, attack: Double) -> Double {
        if t < attack { return t / max(attack, 0.0001) }
        let remain = max(duration - t, 0)
        let release = max(duration - attack, 0.0001)
        return max(0, remain / release)
    }

    private static func delayed(_ samples: [Float], by seconds: Double) -> [Float] {
        let pad = Int(seconds * sampleRate)
        return [Float](repeating: 0, count: pad) + samples
    }

    private static func mixIn(_ dest: inout [Float], _ src: [Float]) {
        if src.count > dest.count {
            dest.append(contentsOf: repeatElement(0, count: src.count - dest.count))
        }
        for i in 0..<src.count {
            dest[i] += src[i]
        }
    }

    private static func applyLowpass(_ mix: inout [Float], cutoff: Double) {
        let rc = 1.0 / (2 * Double.pi * max(cutoff, 200))
        let dt = 1.0 / sampleRate
        let alpha = Float(dt / (rc + dt))
        var prev: Float = 0
        for i in 0..<mix.count {
            prev += alpha * (mix[i] - prev)
            mix[i] = prev
        }
    }

    private static func scale(_ mix: inout [Float], by level: Float) {
        let peak = peak(mix)
        let norm: Float = peak > 0.95 ? 0.95 / peak : 1
        for i in 0..<mix.count {
            mix[i] *= level * norm
        }
    }

    private static func fadeEdges(_ mix: inout [Float], frames: Int) {
        let n = min(frames, mix.count / 2)
        guard n > 0 else { return }
        for i in 0..<n {
            let g = Float(i) / Float(n)
            mix[i] *= g
            mix[mix.count - 1 - i] *= g
        }
    }
}
