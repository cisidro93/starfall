import Foundation

/// Procedural 44.1 kHz 16-bit stereo aerospace sound effects and seamless ambience beds.
/// Built atop `StarfallAudioDSP` with deterministic PRNG noise, phase-integrated
/// oscillators, resonant filters, and soft-clip saturation.
enum StarfallSoundSynth {
    private typealias DSP = StarfallAudioDSP

    // MARK: - Weapon Effects (3-Variant Pools)

    /// Three subtle pitch and hardpoint-pan variants for pulse laser discharges.
    static func makePulseLaserVariants() -> [Data] {
        let specs: [(Double, Double)] = [(0.97, -0.14), (1.00, 0.03), (1.035, 0.14)]
        return specs.enumerated().map { idx, spec in
            makePulseLaser(pitch: spec.0, pan: spec.1, seed: 0x1010 + UInt64(idx * 97))
        }
    }

    private static func makePulseLaser(pitch: Double, pan: Double, seed: UInt64) -> Data {
        var rng = DSP.NoiseRNG(seed: seed)
        var mainOsc = DSP.PhaseOsc(), harmOsc = DSP.PhaseOsc(), subOsc = DSP.PhaseOsc()
        var capFilter = DSP.BiquadFilter()
        capFilter.configure(mode: .bandPass, freq: 3_400.0 * pitch, q: 1.8)

        return DSP.renderOneShot(duration: 0.165, gain: 0.42, pan: pan, cabinReflect: 0.16) { t, dur in
            let attack = min(1.0, t / 0.0025)
            let capCrack = capFilter.process(rng.nextUnit()) * exp(-t * 140.0) * 0.72
            let freq = (240.0 + 1_260.0 * exp(-t * 24.0)) * pitch
            let mainTone = mainOsc.stepSin(freq: freq)
            let overtone = harmOsc.stepSin(freq: freq * 2.03 + mainTone * 110.0)
            let plasmaEnv = attack * exp(-t * 17.0) * (1.0 - (t / dur) * 0.35)
            let plasma = DSP.softClip((mainTone * 0.78 + overtone * 0.34) * 1.65) * plasmaEnv * 0.68
            let subPunch = subOsc.stepSin(freq: (54.0 + 98.0 * exp(-t * 42.0)) * pitch) * attack * exp(-t * 28.0) * 0.48
            return capCrack + plasma + subPunch
        }
    }

    /// Three subtle variants for rotary multi-cannon / point-defense bursts.
    static func makeCannonBurstVariants() -> [Data] {
        let specs: [(Double, Double)] = [(0.96, 0.15), (1.00, -0.11), (1.045, 0.07)]
        return specs.enumerated().map { idx, spec in
            makeCannonBurst(pitch: spec.0, pan: spec.1, seed: 0x2020 + UInt64(idx * 131))
        }
    }

    private static func makeCannonBurst(pitch: Double, pan: Double, seed: UInt64) -> Data {
        var rng = DSP.NoiseRNG(seed: seed)
        var pink = DSP.PinkNoise()
        var bodyOsc = DSP.PhaseOsc(), ringA = DSP.PhaseOsc(), ringB = DSP.PhaseOsc()
        var crackFilter = DSP.BiquadFilter()
        var step = 0

        return DSP.renderOneShot(duration: 0.115, gain: 0.46, pan: pan, cabinReflect: 0.18) { t, _ in
            let attack = min(1.0, t / 0.0018)
            let breechFreq = (56.0 + 165.0 * exp(-t * 48.0)) * pitch
            let breech = DSP.softClip(bodyOsc.stepSin(freq: breechFreq) * 2.1) * attack * exp(-t * 29.0) * 0.76
            if step % 16 == 0 {
                crackFilter.configure(mode: .bandPass, freq: (900.0 + 1_850.0 * exp(-t * 55.0)) * pitch, q: 1.4)
            }
            step += 1
            let raw = rng.nextUnit() * 0.55 + pink.next(rng.nextUnit()) * 0.45
            let crack = DSP.softClip(crackFilter.process(raw) * 2.2) * attack * exp(-t * 36.0) * 0.65
            let metal = (ringA.stepSin(freq: 1_180.0 * pitch) * 0.6 + ringB.stepSin(freq: 1_910.0 * pitch) * 0.4) * exp(-t * 52.0) * 0.16
            return breech + crack + metal
        }
    }

    // MARK: - Avionics, Propulsion & Combat Effects

    /// Clean twin-pulse naval avionics target lock chime.
    static func makeTargetLock() -> Data {
        var rng = DSP.NoiseRNG(seed: 0x3030)
        var osc = DSP.PhaseOsc(), harm = DSP.PhaseOsc()
        var tickHP = DSP.OnePoleFilter()

        return DSP.renderOneShot(duration: 0.185, gain: 0.28, cabinReflect: 0.10) { t, _ in
            let first = t < 0.058
            let second = t >= 0.076 && t < 0.180
            guard first || second else { return 0.0 }
            let localT = first ? t : (t - 0.076)
            let pulseDur = first ? 0.058 : 0.104
            let freq = first ? 987.77 : 1_318.51
            let env = DSP.smoothPulseEnvelope(localT: localT, duration: pulseDur, attack: 0.003, release: 0.022)
            let tone = osc.stepSin(freq: freq) * 0.86 + harm.stepSin(freq: freq * 2.0) * 0.14
            let tick = tickHP.highPass(rng.nextUnit(), cutoff: 2_600.0) * exp(-localT * 260.0) * 0.12
            return (tone + tick) * env
        }
    }

    /// Warm resonant metallic lock-on + confirmation triad for scoop & contracts.
    static func makeTractorScoop() -> Data {
        var latch = DSP.PhaseOsc(), nA = DSP.PhaseOsc(), nB = DSP.PhaseOsc(), nC = DSP.PhaseOsc(), hi = DSP.PhaseOsc()
        return DSP.renderOneShot(duration: 0.36, gain: 0.32, cabinReflect: 0.14) { t, _ in
            let thud = latch.stepSin(freq: 165.0 + 95.0 * min(1.0, t / 0.04)) * min(1.0, t / 0.003) * exp(-t * 42.0) * 0.36
            let eA = DSP.chimeEnv(t: t, start: 0.015, decay: 11.0)
            let eB = DSP.chimeEnv(t: t, start: 0.095, decay: 10.0)
            let eC = DSP.chimeEnv(t: t, start: 0.175, decay: 8.5)
            let triad = nA.stepSin(freq: 523.25) * eA * 0.38 + nB.stepSin(freq: 659.25) * eB * 0.40 +
                        nC.stepSin(freq: 783.99) * eC * 0.44 + hi.stepSin(freq: 1_046.50) * eC * 0.14
            return thud + triad
        }
    }

    /// Heavy fusion-torch ignition thump + roaring broadband plasma exhaust + turbine rise.
    static func makeBoostSurge() -> Data {
        let dur = 0.78
        var rngL = DSP.NoiseRNG(seed: 0x4041), rngR = DSP.NoiseRNG(seed: 0x4042)
        var pinkL = DSP.PinkNoise(), pinkR = DSP.PinkNoise()
        var thumpOsc = DSP.PhaseOsc(), turbA = DSP.PhaseOsc(), turbB = DSP.PhaseOsc()
        var bpL = DSP.BiquadFilter(), bpR = DSP.BiquadFilter()
        var rumL = DSP.OnePoleFilter(), rumR = DSP.OnePoleFilter()

        return DSP.renderStereo(duration: dur, fadeIn: 0.004, fadeOut: 0.03) { i, t in
            let p = t / dur
            if i % 32 == 0 {
                let sweep = 280.0 + 1_120.0 * sin(min(1.0, p * 1.15) * .pi)
                bpL.configure(mode: .bandPass, freq: sweep, q: 1.25)
                bpR.configure(mode: .bandPass, freq: sweep * 1.04, q: 1.25)
            }
            let attack = min(1.0, t / 0.008)
            let tail = 1.0 - max(0.0, (p - 0.58) / 0.42)
            let env = attack * tail * tail
            let thump = DSP.softClip(thumpOsc.stepSin(freq: 42.0 + 95.0 * exp(-t * 16.0)) * 2.0) * attack * exp(-t * 7.5) * 0.72
            let tFreq = 110.0 + 235.0 * (1.0 - exp(-t * 4.5))
            let turb = (turbA.stepSin(freq: tFreq) * 0.65 + turbB.stepSin(freq: tFreq * 1.5) * 0.35) * env * 0.34
            let nL = pinkL.next(rngL.nextUnit()), nR = pinkR.next(rngR.nextUnit())
            let roarL = (bpL.process(nL) * 0.72 + rumL.lowPass(nL, cutoff: 175.0) * 0.55) * env * 0.85
            let roarR = (bpR.process(nR) * 0.72 + rumR.lowPass(nR, cutoff: 175.0) * 0.55) * env * 0.85
            return (DSP.softClip((thump + turb + roarL) * 1.25) * 0.42, DSP.softClip((thump + turb + roarR) * 1.25) * 0.42)
        }
    }

    /// Deep resonant gravitational harmonic swell + rising filtered tension sweep.
    static func makeTransitDriveCharge() -> Data {
        let dur = 1.15
        var rngL = DSP.NoiseRNG(seed: 0x5051), rngR = DSP.NoiseRNG(seed: 0x5052)
        var pinkL = DSP.PinkNoise(), pinkR = DSP.PinkNoise()
        var subOsc = DSP.PhaseOsc(), fifthOsc = DSP.PhaseOsc(), lOsc = DSP.PhaseOsc(), rOsc = DSP.PhaseOsc(), lfo = DSP.PhaseOsc()
        var sweepL = DSP.BiquadFilter(), sweepR = DSP.BiquadFilter()

        return DSP.renderStereo(duration: dur, fadeIn: 0.012, fadeOut: 0.04) { i, t in
            let p = t / dur, rise = p * p, swell = sin(min(1.0, p) * .pi)
            if i % 32 == 0 {
                let fc = 220.0 + 2_550.0 * rise
                sweepL.configure(mode: .bandPass, freq: fc, q: 3.2)
                sweepR.configure(mode: .bandPass, freq: fc * 1.03, q: 3.2)
            }
            let base = 62.0 + 128.0 * rise
            let mod = 0.84 + 0.16 * lfo.stepSin(freq: 3.5 + 7.5 * p)
            let core = subOsc.stepSin(freq: base) * 0.46 + fifthOsc.stepSin(freq: base * 1.498) * 0.28
            let cL = lOsc.stepSin(freq: base * 2.005) * 0.22, cR = rOsc.stepSin(freq: base * 1.995) * 0.22
            let tenL = sweepL.process(pinkL.next(rngL.nextUnit())) * (0.18 + 0.62 * p)
            let tenR = sweepR.process(pinkR.next(rngR.nextUnit())) * (0.18 + 0.62 * p)
            return (DSP.softClip(((core + cL) * mod + tenL) * swell * 1.2) * 0.38,
                    DSP.softClip(((core + cR) * mod + tenR) * swell * 1.2) * 0.38)
        }
    }

    /// Cinematic sub-bass arrival shockwave (36-48 Hz) + stereo hull creak & metallic ring-down.
    static func makeTransitArrivalBoom() -> Data {
        var rngL = DSP.NoiseRNG(seed: 0x6061), rngR = DSP.NoiseRNG(seed: 0x6062)
        var pinkL = DSP.PinkNoise(), pinkR = DSP.PinkNoise()
        var subOsc = DSP.PhaseOsc(), punchOsc = DSP.PhaseOsc()
        var hL1 = DSP.PhaseOsc(), hL2 = DSP.PhaseOsc(), hR1 = DSP.PhaseOsc(), hR2 = DSP.PhaseOsc()
        var washL = DSP.OnePoleFilter(), washR = DSP.OnePoleFilter()

        return DSP.renderStereo(duration: 0.95, fadeIn: 0.002, fadeOut: 0.05) { _, t in
            let attack = min(1.0, t / 0.004)
            let sub = subOsc.stepSin(freq: 38.0 + 118.0 * exp(-t * 14.0)) * attack * exp(-t * 3.1) * 0.85
            let punch = punchOsc.stepSin(freq: 52.0 + 140.0 * exp(-t * 32.0)) * attack * exp(-t * 11.0) * 0.42
            let fc = 160.0 + 1_100.0 * exp(-t * 8.0)
            let wEnv = attack * exp(-t * 4.2) * 0.65
            let sL = washL.lowPass(pinkL.next(rngL.nextUnit()), cutoff: fc) * wEnv
            let sR = washR.lowPass(pinkR.next(rngR.nextUnit()), cutoff: fc) * wEnv
            let hEnv = exp(-t * 3.8) * min(1.0, t / 0.03) * 0.14
            let drift = 1.0 - 0.04 * min(1.0, t / 0.7)
            let cL = (hL1.stepSin(freq: 238.0 * drift) * 0.6 + hL2.stepSin(freq: 592.0 * drift) * 0.4) * hEnv
            let cR = (hR1.stepSin(freq: 247.0 * drift) * 0.6 + hR2.stepSin(freq: 618.0 * drift) * 0.4) * hEnv
            return (DSP.softClip((sub + punch + sL + cL) * 1.35) * 0.48,
                    DSP.softClip((sub + punch + sR + cR) * 1.35) * 0.48)
        }
    }

    /// Electric plasma impact crackle + filtered energy discharge.
    static func makeShieldHit() -> Data {
        var rng = DSP.NoiseRNG(seed: 0x7070)
        var carrier = DSP.PhaseOsc(), modA = DSP.PhaseOsc(), modB = DSP.PhaseOsc(), thump = DSP.PhaseOsc()
        var bp = DSP.BiquadFilter()
        var step = 0

        return DSP.renderOneShot(duration: 0.24, gain: 0.38, cabinReflect: 0.20) { t, _ in
            let attack = min(1.0, t / 0.002)
            if step % 16 == 0 {
                bp.configure(mode: .bandPass, freq: 450.0 + 2_700.0 * exp(-t * 18.0), q: 1.5)
            }
            step += 1
            let mod = modA.stepSin(freq: 83.0) * 175.0 + modB.stepSin(freq: 147.0) * 95.0
            let cFreq = max(90.0, 210.0 + 490.0 * exp(-t * 14.0) + mod)
            let electric = DSP.softClip(carrier.stepSin(freq: cFreq) * 1.7) * attack * exp(-t * 14.0) * 0.56
            let crackle = bp.process(rng.nextUnit()) * attack * exp(-t * 18.0) * 0.68
            let impact = thump.stepSin(freq: 58.0 + 85.0 * exp(-t * 35.0)) * attack * exp(-t * 24.0) * 0.36
            return electric + crackle + impact
        }
    }

    /// Metallic hull thud + urgent naval two-pulse caution klaxon.
    static func makeHullWarning() -> Data {
        var rng = DSP.NoiseRNG(seed: 0x8080)
        var impact = DSP.PhaseOsc(), clangA = DSP.PhaseOsc(), clangB = DSP.PhaseOsc(), hornA = DSP.PhaseOsc(), hornB = DSP.PhaseOsc()
        var hornLP = DSP.OnePoleFilter()
        var debrisBP = DSP.BiquadFilter()
        debrisBP.configure(mode: .bandPass, freq: 920.0, q: 1.6)

        return DSP.renderOneShot(duration: 0.44, gain: 0.40, cabinReflect: 0.18) { t, _ in
            let thud = DSP.softClip(impact.stepSin(freq: 48.0 + 130.0 * exp(-t * 38.0)) * 2.0) * min(1.0, t / 0.002) * exp(-t * 18.0) * 0.72
            let clang = (clangA.stepSin(freq: 412.0) * 0.55 + clangB.stepSin(freq: 694.0) * 0.45) * exp(-t * 26.0) * 0.24
            let rattle = debrisBP.process(rng.nextUnit()) * exp(-t * 28.0) * 0.28
            let p1 = t >= 0.045 && t < 0.190, p2 = t >= 0.240 && t < 0.405
            var klaxon = 0.0
            if p1 || p2 {
                let localT = p1 ? (t - 0.045) : (t - 0.240)
                let env = DSP.smoothPulseEnvelope(localT: localT, duration: p1 ? 0.145 : 0.165, attack: 0.006, release: 0.018)
                let raw = DSP.softClip((hornA.stepSin(freq: 587.33) * 0.65 + hornB.stepSin(freq: 880.0) * 0.35) * 2.2)
                klaxon = hornLP.lowPass(raw, cutoff: 1_750.0) * env * 0.44
            }
            return thud + clang + rattle + klaxon
        }
    }

    /// Multi-stage detonation: sharp crack transient + roaring debris wash + sub-bass collapse.
    static func makeExplosion() -> Data {
        var rngL = DSP.NoiseRNG(seed: 0x9091), rngR = DSP.NoiseRNG(seed: 0x9092)
        var pinkL = DSP.PinkNoise(), pinkR = DSP.PinkNoise()
        var subOsc = DSP.PhaseOsc()
        var crackBP = DSP.BiquadFilter()
        crackBP.configure(mode: .bandPass, freq: 2_300.0, q: 1.2)
        var washL = DSP.OnePoleFilter(), washR = DSP.OnePoleFilter()

        return DSP.renderStereo(duration: 0.95, fadeIn: 0.0015, fadeOut: 0.05) { _, t in
            let attack = min(1.0, t / 0.002)
            let nL = rngL.nextUnit(), nR = rngR.nextUnit()
            let crack = crackBP.process((nL + nR) * 0.5) * attack * exp(-t * 48.0) * 0.78
            let fc = 210.0 + 2_600.0 * exp(-t * 5.2)
            let dEnv = min(1.0, t / 0.014) * exp(-t * 3.0) * 0.95
            let roarL = washL.lowPass(pinkL.next(nL), cutoff: fc) * dEnv
            let roarR = washR.lowPass(pinkR.next(nR), cutoff: fc) * dEnv
            let sub = DSP.softClip(subOsc.stepSin(freq: 34.0 + 86.0 * exp(-t * 9.5)) * 1.9) * attack * exp(-t * 3.3) * 0.76
            return (DSP.softClip((crack + roarL + sub) * 1.35) * 0.48, DSP.softClip((crack + roarR + sub) * 1.35) * 0.48)
        }
    }

    // MARK: - Tactile Avionics UI & Docking Effects

    /// Subtle milled mechanical switch click for navigation ticks.
    static func makeUINavTick() -> Data {
        var rng = DSP.NoiseRNG(seed: 0xA010), osc = DSP.PhaseOsc()
        var bp = DSP.BiquadFilter()
        bp.configure(mode: .bandPass, freq: 2_350.0, q: 2.0)
        return DSP.renderOneShot(duration: 0.028, gain: 0.22, cabinReflect: 0.04) { t, _ in
            let snap = bp.process(rng.nextUnit()) * exp(-t * 320.0) * 0.80
            let body = osc.stepSin(freq: 380.0 + 240.0 * exp(-t * 180.0)) * exp(-t * 190.0) * 0.42
            return snap + body
        }
    }

    /// Crisp avionics relay confirmation blip.
    static func makeUIConfirm() -> Data {
        var rng = DSP.NoiseRNG(seed: 0xA020), osc = DSP.PhaseOsc()
        var bp = DSP.BiquadFilter()
        bp.configure(mode: .bandPass, freq: 2_600.0, q: 1.8)
        return DSP.renderOneShot(duration: 0.115, gain: 0.24, cabinReflect: 0.08) { t, _ in
            let relay = bp.process(rng.nextUnit()) * exp(-t * 280.0) * 0.45
            let second = t >= 0.042
            let env = DSP.smoothPulseEnvelope(localT: second ? (t - 0.042) : t, duration: second ? 0.072 : 0.040, attack: 0.0025, release: 0.018)
            return relay + osc.stepSin(freq: second ? 1_108.73 : 739.99) * env * 0.72
        }
    }

    /// Muted downward avionics cancel tone.
    static func makeUICancel() -> Data {
        var osc = DSP.PhaseOsc(), lp = DSP.OnePoleFilter()
        return DSP.renderOneShot(duration: 0.13, gain: 0.22, cabinReflect: 0.06) { t, _ in
            let second = t >= 0.052
            let env = DSP.smoothPulseEnvelope(localT: second ? (t - 0.052) : t, duration: second ? 0.076 : 0.050, attack: 0.003, release: 0.022)
            return lp.lowPass(DSP.softClip(osc.stepSin(freq: second ? 415.30 : 587.33) * 1.35), cutoff: 1_100.0) * env * 0.75
        }
    }

    /// Heavy airlock magnetic docking clamp slam + pressurized air-equalization hiss.
    static func makeDockingClamp() -> Data {
        var rngL = DSP.NoiseRNG(seed: 0xB011), rngR = DSP.NoiseRNG(seed: 0xB012)
        var pinkL = DSP.PinkNoise(), pinkR = DSP.PinkNoise()
        var slamOsc = DSP.PhaseOsc(), latchA = DSP.PhaseOsc(), latchB = DSP.PhaseOsc()
        var hissL = DSP.BiquadFilter(), hissR = DSP.BiquadFilter()

        return DSP.renderStereo(duration: 0.85, fadeIn: 0.002, fadeOut: 0.04) { i, t in
            if i % 32 == 0 {
                let fc = 1_350.0 + 1_900.0 * exp(-max(0.0, t - 0.20) * 3.8)
                hissL.configure(mode: .bandPass, freq: fc, q: 1.1)
                hissR.configure(mode: .bandPass, freq: fc * 1.05, q: 1.1)
            }
            let slam = DSP.softClip(slamOsc.stepSin(freq: 38.0 + 115.0 * exp(-t * 24.0)) * 2.1) * min(1.0, t / 0.003) * exp(-t * 9.5) * 0.82
            let t2 = max(0.0, t - 0.092)
            let boltEnv = (t >= 0.092 ? 1.0 : 0.0) * min(1.0, t2 / 0.002) * exp(-t2 * 24.0)
            let metal = (latchA.stepSin(freq: 318.0) * 0.55 + latchB.stepSin(freq: 562.0) * 0.45) * (exp(-t * 16.0) * 0.28 + boltEnv * 0.42)
            var airL = 0.0, airR = 0.0
            if t >= 0.19 {
                let ht = t - 0.19
                let airEnv = min(1.0, ht / 0.06) * exp(-ht * 3.4) * 0.48
                airL = hissL.process(pinkL.next(rngL.nextUnit()) * 0.5 + rngL.nextUnit() * 0.5) * airEnv
                airR = hissR.process(pinkR.next(rngR.nextUnit()) * 0.5 + rngR.nextUnit() * 0.5) * airEnv
            }
            return (DSP.softClip((slam + metal * 0.9 + airL) * 1.25) * 0.44,
                    DSP.softClip((slam + metal * 1.1 + airR) * 1.25) * 0.44)
        }
    }

    // MARK: - Seamless Stereo Looping Ambience Beds

    /// Deep 48 Hz shipboard reactor hum + filtered life-support air-recycler bed (4.0s exact cycles).
    static func makeCabinReactorLoop() -> Data {
        let loopFrames = Int(4.0 * DSP.sampleRateDouble)
        let (nL, nR) = DSP.renderSeamlessNoiseBed(loopFrames: loopFrames, seedL: 0xC101, seedR: 0xC102, lowPassHz: 860.0, highPassHz: 210.0)
        var left = [Double](repeating: 0.0, count: loopFrames), right = [Double](repeating: 0.0, count: loopFrames)
        for i in 0..<loopFrames {
            let t = Double(i) * DSP.invSampleRate
            let breath = 0.88 + 0.12 * sin(DSP.twoPi * 0.25 * t)
            let hL = (sin(DSP.twoPi * 48.0 * t) * 0.54 + sin(DSP.twoPi * 72.0 * t + 0.25) * 0.16 +
                      sin(DSP.twoPi * 96.0 * t) * 0.22 + sin(DSP.twoPi * 144.0 * t + 0.4) * 0.08) * breath
            let hR = (sin(DSP.twoPi * 48.0 * t + 0.14) * 0.54 + sin(DSP.twoPi * 72.0 * t + 0.45) * 0.16 +
                      sin(DSP.twoPi * 96.0 * t + 0.22) * 0.22 + sin(DSP.twoPi * 144.0 * t + 0.7) * 0.08) * breath
            left[i] = DSP.softClip((hL * 0.52 + nL[i] * 0.22) * 1.1) * 0.34
            right[i] = DSP.softClip((hR * 0.52 + nR[i] * 0.22) * 1.1) * 0.34
        }
        return DSP.encodeStereoWAV(left: left, right: right)
    }

    /// Broadband filtered fusion-drive roar + harmonic turbine hum for live rate/volume modulation (3.0s exact cycles).
    static func makeThrusterBurnLoop() -> Data {
        let loopFrames = Int(3.0 * DSP.sampleRateDouble)
        let (rL, rR) = DSP.renderSeamlessNoiseBed(loopFrames: loopFrames, seedL: 0xC201, seedR: 0xC202, lowPassHz: 740.0, highPassHz: 42.0)
        var left = [Double](repeating: 0.0, count: loopFrames), right = [Double](repeating: 0.0, count: loopFrames)
        for i in 0..<loopFrames {
            let t = Double(i) * DSP.invSampleRate
            let flutter = 0.90 + 0.10 * sin(DSP.twoPi * 1.0 * t)
            let tL = (sin(DSP.twoPi * 60.0 * t) * 0.45 + sin(DSP.twoPi * 90.0 * t + 0.2) * 0.25 +
                      sin(DSP.twoPi * 120.0 * t) * 0.20 + sin(DSP.twoPi * 180.0 * t + 0.3) * 0.10) * flutter
            let tR = (sin(DSP.twoPi * 60.0 * t + 0.18) * 0.45 + sin(DSP.twoPi * 90.0 * t + 0.4) * 0.25 +
                      sin(DSP.twoPi * 120.0 * t + 0.15) * 0.20 + sin(DSP.twoPi * 180.0 * t + 0.6) * 0.10) * flutter
            left[i] = DSP.softClip((rL[i] * 0.78 + tL * 0.36) * 1.35) * 0.44
            right[i] = DSP.softClip((rR[i] * 0.78 + tR * 0.36) * 1.35) * 0.44
        }
        return DSP.encodeStereoWAV(left: left, right: right)
    }

    /// Muted orbital station docking bay ambience: structural resonance + ventilation bed (4.0s exact cycles).
    static func makeStationHangarLoop() -> Data {
        let loopFrames = Int(4.0 * DSP.sampleRateDouble)
        let (vL, vR) = DSP.renderSeamlessNoiseBed(loopFrames: loopFrames, seedL: 0xC301, seedR: 0xC302, lowPassHz: 560.0, highPassHz: 115.0)
        var left = [Double](repeating: 0.0, count: loopFrames), right = [Double](repeating: 0.0, count: loopFrames)
        for i in 0..<loopFrames {
            let t = Double(i) * DSP.invSampleRate
            let dL = 0.82 + 0.18 * sin(DSP.twoPi * 0.25 * t)
            let dR = 0.82 + 0.18 * sin(DSP.twoPi * 0.25 * t + 0.9)
            let bL = (sin(DSP.twoPi * 40.0 * t) * 0.50 + sin(DSP.twoPi * 60.0 * t + 0.3) * 0.32 + sin(DSP.twoPi * 100.0 * t) * 0.18) * dL
            let bR = (sin(DSP.twoPi * 40.0 * t + 0.25) * 0.50 + sin(DSP.twoPi * 60.0 * t + 0.6) * 0.32 + sin(DSP.twoPi * 100.0 * t + 0.4) * 0.18) * dR
            left[i] = DSP.softClip((bL * 0.44 + vL[i] * 0.34) * 1.1) * 0.32
            right[i] = DSP.softClip((bR * 0.44 + vR[i] * 0.34) * 1.1) * 0.32
        }
        return DSP.encodeStereoWAV(left: left, right: right)
    }
}
