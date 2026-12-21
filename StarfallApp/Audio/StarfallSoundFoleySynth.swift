import Foundation

/// Extended procedural foley, mining, avionics, transit tunnel, and adaptive
/// underscore beds synthesized off `@MainActor` at 44.1 kHz 16-bit stereo.
enum StarfallSoundFoleySynth {
    private typealias DSP = StarfallAudioDSP

    // MARK: - Transit Drive Charge (2.4s) & Tunnel Loop (3.2s)

    /// Continuous rising harmonic + turbine tension swell synchronized with countdown.
    static func makeTransitDriveChargeLong() -> Data {
        let dur = 2.40
        var rngL = DSP.NoiseRNG(seed: 0xD011), rngR = DSP.NoiseRNG(seed: 0xD012)
        var pinkL = DSP.PinkNoise(), pinkR = DSP.PinkNoise()
        var subOsc = DSP.PhaseOsc(), fifthOsc = DSP.PhaseOsc(), lOsc = DSP.PhaseOsc(), rOsc = DSP.PhaseOsc()
        var lfo = DSP.PhaseOsc(), sweepL = DSP.BiquadFilter(), sweepR = DSP.BiquadFilter()

        return DSP.renderStereo(duration: dur, fadeIn: 0.03, fadeOut: 0.06) { i, t in
            let p = t / dur
            let rise = p * p
            if i % 32 == 0 {
                let fc = 180.0 + 2_600.0 * rise
                sweepL.configure(mode: .bandPass, freq: fc, q: 3.4)
                sweepR.configure(mode: .bandPass, freq: fc * 1.035, q: 3.4)
            }
            let swell = min(1.0, p / 0.14) * (1.0 - 0.12 * max(0.0, (p - 0.92) / 0.08))
            let base = 52.0 + 138.0 * rise
            let mod = 0.86 + 0.14 * lfo.stepSin(freq: 2.5 + 8.0 * p)
            let core = subOsc.stepSin(freq: base) * 0.48 + fifthOsc.stepSin(freq: base * 1.498) * 0.28
            let cL = lOsc.stepSin(freq: base * 2.006) * 0.24
            let cR = rOsc.stepSin(freq: base * 1.994) * 0.24
            let tenL = sweepL.process(pinkL.next(rngL.nextUnit())) * (0.14 + 0.68 * p)
            let tenR = sweepR.process(pinkR.next(rngR.nextUnit())) * (0.14 + 0.68 * p)
            return (
                DSP.softClip(((core + cL) * mod + tenL) * swell * 1.18) * 0.38,
                DSP.softClip(((core + cR) * mod + tenR) * swell * 1.18) * 0.38
            )
        }
    }

    /// Cavernous, time-dilated sub-bass transit corridor loop (3.2s exact cycles).
    static func makePhaseTransitTunnelLoop() -> Data {
        let loopFrames = Int(3.2 * DSP.sampleRateDouble)
        let (nL, nR) = DSP.renderSeamlessNoiseBed(
            loopFrames: loopFrames,
            fadeSec: 0.45,
            seedL: 0xD101,
            seedR: 0xD102,
            lowPassHz: 620.0,
            highPassHz: 38.0
        )
        var left = [Double](repeating: 0.0, count: loopFrames)
        var right = [Double](repeating: 0.0, count: loopFrames)
        let fBase = 37.5 // 120 cycles over 3.2s
        for i in 0..<loopFrames {
            let t = Double(i) * DSP.invSampleRate
            let swell = 0.78 + 0.22 * sin(DSP.twoPi * 0.625 * t)
            let shimmer = 0.85 + 0.15 * sin(DSP.twoPi * 1.25 * t + 0.7)
            let dL = (sin(DSP.twoPi * fBase * t) * 0.56 + sin(DSP.twoPi * (fBase * 1.5) * t) * 0.28 + sin(DSP.twoPi * 150.0 * t) * 0.14 * shimmer) * swell
            let dR = (sin(DSP.twoPi * fBase * t + 0.22) * 0.56 + sin(DSP.twoPi * (fBase * 1.5) * t + 0.4) * 0.28 + sin(DSP.twoPi * 150.0 * t + 0.9) * 0.14 * shimmer) * swell
            left[i] = DSP.softClip((dL * 0.65 + nL[i] * 0.72) * 1.25) * 0.46
            right[i] = DSP.softClip((dR * 0.65 + nR[i] * 0.72) * 1.25) * 0.46
        }
        return DSP.encodeStereoWAV(left: left, right: right)
    }

    // MARK: - Shield, Hit Confirm & Weapon Feedback

    static func makeShieldCollapse() -> Data {
        var rng = DSP.NoiseRNG(seed: 0xD201)
        var osc = DSP.PhaseOsc(), sub = DSP.PhaseOsc()
        var bp = DSP.BiquadFilter()
        var step = 0
        return DSP.renderOneShot(duration: 0.55, gain: 0.42, cabinReflect: 0.20) { t, dur in
            if step % 24 == 0 {
                bp.configure(mode: .bandPass, freq: max(120.0, 2_200.0 * exp(-t * 5.2)), q: 2.0)
            }
            step += 1
            let p = t / dur
            let dropFreq = 540.0 * exp(-t * 4.4) + 52.0
            let whine = osc.stepSin(freq: dropFreq) * (1.0 - p * 0.4) * exp(-t * 3.4) * 0.65
            let crack = bp.process(rng.nextUnit()) * exp(-t * 6.5) * 0.58
            let thud = sub.stepSin(freq: 42.0 + 75.0 * exp(-t * 14.0)) * exp(-t * 7.5) * 0.50
            return whine + crack + thud
        }
    }

    static func makeShieldOnline() -> Data {
        var oscA = DSP.PhaseOsc(), oscB = DSP.PhaseOsc(), harm = DSP.PhaseOsc()
        return DSP.renderOneShot(duration: 0.34, gain: 0.26, cabinReflect: 0.14) { t, _ in
            let e1 = DSP.chimeEnv(t: t, start: 0.0, decay: 10.5)
            let e2 = DSP.chimeEnv(t: t, start: 0.085, decay: 8.0)
            let s1 = oscA.stepSin(freq: 523.25) * e1 * 0.48
            let s2 = (oscB.stepSin(freq: 783.99) * 0.7 + harm.stepSin(freq: 1_046.5) * 0.3) * e2 * 0.52
            return s1 + s2
        }
    }

    static func makeHitConfirm(shieldHit: Bool) -> Data {
        var osc = DSP.PhaseOsc(), rng = DSP.NoiseRNG(seed: shieldHit ? 0xD301 : 0xD302)
        var bp = DSP.BiquadFilter()
        bp.configure(mode: .bandPass, freq: shieldHit ? 2_900.0 : 960.0, q: 2.2)
        return DSP.renderOneShot(duration: shieldHit ? 0.045 : 0.055, gain: 0.20, cabinReflect: 0.05) { t, _ in
            let env = min(1.0, t / 0.0015) * exp(-t * (shieldHit ? 95.0 : 72.0))
            let tone = osc.stepSin(freq: shieldHit ? 1_480.0 : 210.0 + 180.0 * exp(-t * 90.0)) * env * 0.65
            let click = bp.process(rng.nextUnit()) * exp(-t * 160.0) * 0.42
            return tone + click
        }
    }

    static func makeWeaponDryClick() -> Data {
        var rng = DSP.NoiseRNG(seed: 0xD401), osc = DSP.PhaseOsc()
        var bp = DSP.BiquadFilter()
        bp.configure(mode: .bandPass, freq: 1_850.0, q: 3.0)
        return DSP.renderOneShot(duration: 0.036, gain: 0.24, cabinReflect: 0.06) { t, _ in
            let snap = bp.process(rng.nextUnit()) * exp(-t * 280.0) * 0.85
            let body = osc.stepSin(freq: 260.0) * exp(-t * 180.0) * 0.35
            return snap + body
        }
    }

    // MARK: - Mining & Structural Foley

    static func makeAsteroidCrack() -> Data {
        var rng = DSP.NoiseRNG(seed: 0xD501), pink = DSP.PinkNoise()
        var sub = DSP.PhaseOsc(), lp = DSP.OnePoleFilter()
        var bp = DSP.BiquadFilter()
        bp.configure(mode: .bandPass, freq: 720.0, q: 1.8)
        return DSP.renderOneShot(duration: 0.48, gain: 0.36, cabinReflect: 0.14) { t, _ in
            let attack = min(1.0, t / 0.005)
            let n = pink.next(rng.nextUnit())
            let rumble = lp.lowPass(n, cutoff: 210.0 + 380.0 * exp(-t * 5.0)) * attack * exp(-t * 4.5) * 0.88
            let snap = bp.process(rng.nextUnit()) * exp(-t * 22.0) * 0.55
            let boom = sub.stepSin(freq: 46.0 + 42.0 * exp(-t * 16.0)) * attack * exp(-t * 6.0) * 0.52
            return rumble + snap + boom
        }
    }

    static func makeAsteroidShatter() -> Data {
        var rngL = DSP.NoiseRNG(seed: 0xD511), rngR = DSP.NoiseRNG(seed: 0xD512)
        var pinkL = DSP.PinkNoise(), pinkR = DSP.PinkNoise()
        var sub = DSP.PhaseOsc(), chimeA = DSP.PhaseOsc(), chimeB = DSP.PhaseOsc()
        var lpL = DSP.OnePoleFilter(), lpR = DSP.OnePoleFilter()
        var bpL = DSP.BiquadFilter(), bpR = DSP.BiquadFilter()
        bpL.configure(mode: .bandPass, freq: 2_650.0, q: 2.2)
        bpR.configure(mode: .bandPass, freq: 3_120.0, q: 2.2)

        return DSP.renderStereo(duration: 0.82, fadeIn: 0.002, fadeOut: 0.04) { _, t in
            let attack = min(1.0, t / 0.004)
            let nL = rngL.nextUnit(), nR = rngR.nextUnit()
            let rL = lpL.lowPass(pinkL.next(nL), cutoff: 190.0 + 820.0 * exp(-t * 4.2)) * attack * exp(-t * 3.1) * 0.85
            let rR = lpR.lowPass(pinkR.next(nR), cutoff: 190.0 + 820.0 * exp(-t * 4.2)) * attack * exp(-t * 3.1) * 0.85
            let shardL = bpL.process(nL) * exp(-t * 8.5) * 0.42
            let shardR = bpR.process(nR) * exp(-t * 7.5) * 0.42
            let crystal = (chimeA.stepSin(freq: 1_960.0) * 0.5 + chimeB.stepSin(freq: 2_740.0) * 0.5) * exp(-t * 9.0) * 0.10
            let bass = sub.stepSin(freq: 36.0 + 58.0 * exp(-t * 10.0)) * attack * exp(-t * 4.2) * 0.58
            return (
                DSP.softClip((rL + shardL + crystal + bass) * 1.2) * 0.44,
                DSP.softClip((rR + shardR + crystal + bass) * 1.2) * 0.44
            )
        }
    }

    static func makeHullCreak() -> Data {
        var rng = DSP.NoiseRNG(seed: 0xD601)
        var oscA = DSP.PhaseOsc(), oscB = DSP.PhaseOsc()
        var bp = DSP.BiquadFilter()
        bp.configure(mode: .bandPass, freq: 340.0, q: 4.5)
        return DSP.renderOneShot(duration: 0.46, gain: 0.24, cabinReflect: 0.22) { t, dur in
            let env = sin(min(1.0, t / dur) * .pi)
            let slip = 1.0 - 0.10 * (t / dur) + 0.015 * sin(DSP.twoPi * 11.0 * t)
            let groan = (oscA.stepSin(freq: 148.0 * slip) * 0.55 + oscB.stepSin(freq: 264.0 * slip) * 0.35) * env * 0.48
            let scrape = bp.process(rng.nextUnit()) * env * 0.34
            return groan + scrape
        }
    }

    // MARK: - Avionics Toggles, Pips & VHF Radio Squelch

    static func makeAvionicsToggle(enabled: Bool) -> Data {
        var osc = DSP.PhaseOsc(), rng = DSP.NoiseRNG(seed: enabled ? 0xD701 : 0xD702)
        var bp = DSP.BiquadFilter()
        bp.configure(mode: .bandPass, freq: 2_500.0, q: 2.0)
        let f1 = enabled ? 659.25 : 880.0
        let f2 = enabled ? 987.77 : 587.33
        return DSP.renderOneShot(duration: 0.14, gain: 0.22, cabinReflect: 0.06) { t, _ in
            let second = t >= 0.056
            let env = DSP.smoothPulseEnvelope(localT: second ? (t - 0.056) : t, duration: second ? 0.080 : 0.052, attack: 0.0025, release: 0.020)
            let click = bp.process(rng.nextUnit()) * exp(-t * 280.0) * 0.32
            return click + osc.stepSin(freq: second ? f2 : f1) * env * 0.72
        }
    }

    static func makePipTick(step: Int) -> Data {
        let freqs: [Double] = [587.33, 659.25, 739.99, 880.0]
        let freq = freqs[max(0, min(freqs.count - 1, step))]
        var osc = DSP.PhaseOsc(), rng = DSP.NoiseRNG(seed: 0xD750 + UInt64(step))
        var bp = DSP.BiquadFilter()
        bp.configure(mode: .bandPass, freq: 2_200.0, q: 2.4)
        return DSP.renderOneShot(duration: 0.052, gain: 0.20, cabinReflect: 0.05) { t, dur in
            let env = DSP.smoothPulseEnvelope(localT: t, duration: dur, attack: 0.002, release: 0.014)
            return osc.stepSin(freq: freq) * env * 0.75 + bp.process(rng.nextUnit()) * exp(-t * 260.0) * 0.25
        }
    }

    static func makeRadioSquelch() -> Data {
        var rng = DSP.NoiseRNG(seed: 0xD801), osc = DSP.PhaseOsc()
        var bp = DSP.BiquadFilter()
        bp.configure(mode: .bandPass, freq: 1_550.0, q: 1.4)
        return DSP.renderOneShot(duration: 0.11, gain: 0.20, cabinReflect: 0.06) { t, _ in
            let burst = t < 0.032 ? bp.process(rng.nextUnit()) * exp(-t * 95.0) * 0.85 : 0.0
            let chirpEnv = t >= 0.026 && t < 0.092
                ? DSP.smoothPulseEnvelope(localT: t - 0.026, duration: 0.066, attack: 0.003, release: 0.016)
                : 0.0
            return burst + osc.stepSin(freq: 1_420.0) * chirpEnv * 0.42
        }
    }

    // MARK: - Adaptive Underscore Beds (Deep Space & Combat Tension)

    /// Sparse, glacial wide-stereo harmonic pad for deep-space flight (4.0s exact cycles).
    static func makeExplorationUnderscoreLoop() -> Data {
        let loopFrames = Int(4.0 * DSP.sampleRateDouble)
        let (nL, nR) = DSP.renderSeamlessNoiseBed(
            loopFrames: loopFrames,
            fadeSec: 0.55,
            seedL: 0xE101,
            seedR: 0xE102,
            lowPassHz: 480.0,
            highPassHz: 60.0
        )
        var left = [Double](repeating: 0.0, count: loopFrames)
        var right = [Double](repeating: 0.0, count: loopFrames)
        let fRoot = 55.0   // A1 (220 cycles / 4s)
        let fFifth = 82.5  // ~E2 (330 cycles / 4s)
        let fOct = 110.0   // A2 (440 cycles / 4s)
        let fNinth = 123.75 // ~B2 (495 cycles / 4s)

        for i in 0..<loopFrames {
            let t = Double(i) * DSP.invSampleRate
            let breathA = 0.72 + 0.28 * sin(DSP.twoPi * 0.25 * t)
            let breathB = 0.65 + 0.35 * sin(DSP.twoPi * 0.25 * t + 1.57)
            let pL = (sin(DSP.twoPi * fRoot * t) * 0.44 + sin(DSP.twoPi * fFifth * t + 0.3) * 0.24) * breathA
                + (sin(DSP.twoPi * fOct * t) * 0.16 + sin(DSP.twoPi * fNinth * t + 0.5) * 0.09) * breathB
            let pR = (sin(DSP.twoPi * fRoot * t + 0.18) * 0.44 + sin(DSP.twoPi * fFifth * t + 0.7) * 0.24) * breathA
                + (sin(DSP.twoPi * fOct * t + 0.35) * 0.16 + sin(DSP.twoPi * fNinth * t + 1.1) * 0.09) * breathB
            left[i] = DSP.softClip((pL * 0.62 + nL[i] * 0.18) * 1.1) * 0.34
            right[i] = DSP.softClip((pR * 0.62 + nR[i] * 0.18) * 1.1) * 0.34
        }
        return DSP.encodeStereoWAV(left: left, right: right)
    }

    /// Restrained low-end tactical pulse for active combat engagements (3.2s exact cycles).
    static func makeCombatTensionLoop() -> Data {
        let loopFrames = Int(3.2 * DSP.sampleRateDouble)
        let (nL, nR) = DSP.renderSeamlessNoiseBed(
            loopFrames: loopFrames,
            fadeSec: 0.40,
            seedL: 0xE201,
            seedR: 0xE202,
            lowPassHz: 390.0,
            highPassHz: 45.0
        )
        var left = [Double](repeating: 0.0, count: loopFrames)
        var right = [Double](repeating: 0.0, count: loopFrames)
        let fBass = 50.0  // 160 cycles / 3.2s
        let fMin = 60.0   // minor third tension (192 cycles / 3.2s)
        let beatHz = 1.25 // 4 beats per 3.2s loop

        for i in 0..<loopFrames {
            let t = Double(i) * DSP.invSampleRate
            let beatPhase = (t * beatHz).truncatingRemainder(dividingBy: 1.0)
            let pulse = 0.28 + 0.72 * exp(-beatPhase * 5.2)
            let subBeatPhase = (t * beatHz * 2.0).truncatingRemainder(dividingBy: 1.0)
            let ostinato = exp(-subBeatPhase * 9.0) * 0.26
            let droneL = sin(DSP.twoPi * fBass * t) * 0.56 * pulse + sin(DSP.twoPi * fMin * t) * 0.22 * (0.6 + 0.4 * pulse) + sin(DSP.twoPi * 100.0 * t) * ostinato
            let droneR = sin(DSP.twoPi * fBass * t + 0.12) * 0.56 * pulse + sin(DSP.twoPi * fMin * t + 0.45) * 0.22 * (0.6 + 0.4 * pulse) + sin(DSP.twoPi * 100.0 * t + 0.3) * ostinato
            left[i] = DSP.softClip((droneL * 0.68 + nL[i] * 0.26) * 1.25) * 0.38
            right[i] = DSP.softClip((droneR * 0.68 + nR[i] * 0.26) * 1.25) * 0.38
        }
        return DSP.encodeStereoWAV(left: left, right: right)
    }
}
