import Foundation

/// Low-level 44.1 kHz 16-bit stereo PCM synthesis primitives, filters,
/// seamless crossfade-wrapped noise beds, and WAV serialization.
enum StarfallAudioDSP {
    static let sampleRate: Int = 44_100
    static let sampleRateDouble: Double = 44_100.0
    static let invSampleRate: Double = 1.0 / 44_100.0
    static let twoPi: Double = 2.0 * .pi

    // MARK: - Render Pipelines

    /// Renders a mono one-shot generator into stereo PCM WAV with subtle
    /// hardpoint panning, damped cockpit early reflections, and click-free tapers.
    static func renderOneShot(
        duration: Double,
        gain: Double,
        pan: Double = 0.0,
        cabinReflect: Double = 0.12,
        sampleAt: (Double, Double) -> Double
    ) -> Data {
        let frameCount = max(1, Int(duration * sampleRateDouble))
        var mono = [Double](repeating: 0.0, count: frameCount)
        for i in 0..<frameCount {
            mono[i] = sampleAt(Double(i) * invSampleRate, duration)
        }

        let clampedPan = max(-1.0, min(1.0, pan))
        let angle = (clampedPan + 1.0) * 0.25 * .pi
        let gainL = cos(angle) * 1.41421356 * gain
        let gainR = sin(angle) * 1.41421356 * gain

        let tapL = Int(0.0068 * sampleRateDouble)
        let tapR = Int(0.0114 * sampleRateDouble)
        var reflL = OnePoleFilter()
        var reflR = OnePoleFilter()

        var left = [Double](repeating: 0.0, count: frameCount)
        var right = [Double](repeating: 0.0, count: frameCount)
        for i in 0..<frameCount {
            let dry = mono[i]
            let dL = i >= tapL ? reflL.lowPass(mono[i - tapL], cutoff: 2_100.0) : 0.0
            let dR = i >= tapR ? reflR.lowPass(mono[i - tapR], cutoff: 1_850.0) : 0.0
            left[i] = softClip(dry * gainL + dL * cabinReflect * gain)
            right[i] = softClip(dry * gainR + dR * cabinReflect * gain)
        }

        applyEdgeTaper(&left, &right, fadeInSec: 0.0018, fadeOutSec: min(0.014, duration * 0.2))
        return encodeStereoWAV(left: left, right: right)
    }

    /// Renders a true stereo effect generator with click-free edge tapers.
    static func renderStereo(
        duration: Double,
        fadeIn: Double = 0.002,
        fadeOut: Double = 0.04,
        sampleAt: (Int, Double) -> (Double, Double)
    ) -> Data {
        let frameCount = max(1, Int(duration * sampleRateDouble))
        var left = [Double](repeating: 0.0, count: frameCount)
        var right = [Double](repeating: 0.0, count: frameCount)
        for i in 0..<frameCount {
            let pair = sampleAt(i, Double(i) * invSampleRate)
            left[i] = pair.0
            right[i] = pair.1
        }
        applyEdgeTaper(&left, &right, fadeInSec: fadeIn, fadeOutSec: fadeOut)
        return encodeStereoWAV(left: left, right: right)
    }

    /// Generates stereo decorrelated pink noise shaped by low-pass/high-pass filters
    /// and equal-power crossfade-wrapped across the loop boundary for seamless looping.
    static func renderSeamlessNoiseBed(
        loopFrames: Int,
        fadeSec: Double = 0.35,
        seedL: UInt64,
        seedR: UInt64,
        lowPassHz: Double,
        highPassHz: Double
    ) -> ([Double], [Double]) {
        let warmupFrames = Int(0.20 * sampleRateDouble)
        let fadeFrames = min(loopFrames / 2, max(1, Int(fadeSec * sampleRateDouble)))
        let total = warmupFrames + loopFrames + fadeFrames

        var rngL = NoiseRNG(seed: seedL)
        var rngR = NoiseRNG(seed: seedR)
        var pinkL = PinkNoise()
        var pinkR = PinkNoise()
        var lpL = OnePoleFilter()
        var lpR = OnePoleFilter()
        var hpL = OnePoleFilter()
        var hpR = OnePoleFilter()

        var rawL = [Double](repeating: 0.0, count: loopFrames + fadeFrames)
        var rawR = [Double](repeating: 0.0, count: loopFrames + fadeFrames)

        for i in 0..<total {
            let sL = hpL.highPass(lpL.lowPass(pinkL.next(rngL.nextUnit()), cutoff: lowPassHz), cutoff: highPassHz)
            let sR = hpR.highPass(lpR.lowPass(pinkR.next(rngR.nextUnit()), cutoff: lowPassHz), cutoff: highPassHz)
            if i >= warmupFrames {
                let idx = i - warmupFrames
                rawL[idx] = sL
                rawR[idx] = sR
            }
        }

        var outL = Array(rawL[0..<loopFrames])
        var outR = Array(rawR[0..<loopFrames])
        let invFade = 1.0 / Double(fadeFrames)
        for i in 0..<fadeFrames {
            let u = Double(i) * invFade
            let fadeIn = sin(u * .pi * 0.5)
            let fadeOut = cos(u * .pi * 0.5)
            outL[i] = outL[i] * fadeIn + rawL[loopFrames + i] * fadeOut
            outR[i] = outR[i] * fadeIn + rawR[loopFrames + i] * fadeOut
        }
        return (outL, outR)
    }

    static func applyEdgeTaper(
        _ left: inout [Double],
        _ right: inout [Double],
        fadeInSec: Double,
        fadeOutSec: Double
    ) {
        let count = min(left.count, right.count)
        let inFrames = min(count / 2, max(1, Int(fadeInSec * sampleRateDouble)))
        let outFrames = min(count / 2, max(1, Int(fadeOutSec * sampleRateDouble)))
        for i in 0..<inFrames {
            let g = Double(i) / Double(inFrames)
            left[i] *= g
            right[i] *= g
        }
        for i in 0..<outFrames {
            let idx = count - 1 - i
            let g = Double(i) / Double(outFrames)
            left[idx] *= g
            right[idx] *= g
        }
    }

    static func smoothPulseEnvelope(localT: Double, duration: Double, attack: Double, release: Double) -> Double {
        let a = min(1.0, max(0.0, localT / max(0.0005, attack)))
        let r = min(1.0, max(0.0, (duration - localT) / max(0.0005, release)))
        return a * r
    }

    static func chimeEnv(t: Double, start: Double, decay: Double) -> Double {
        guard t >= start else { return 0.0 }
        let dt = t - start
        return min(1.0, dt / 0.004) * exp(-dt * decay)
    }

    static func softClip(_ x: Double) -> Double {
        tanh(x)
    }

    static func encodeStereoWAV(left: [Double], right: [Double]) -> Data {
        let frameCount = min(left.count, right.count)
        let dataByteCount = frameCount * 4
        var data = Data(capacity: 44 + dataByteCount)

        func appendUInt32(_ val: UInt32) {
            var le = val.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }
        func appendUInt16(_ val: UInt16) {
            var le = val.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }

        data.append(contentsOf: "RIFF".utf8)
        appendUInt32(UInt32(36 + dataByteCount))
        data.append(contentsOf: "WAVE".utf8)
        data.append(contentsOf: "fmt ".utf8)
        appendUInt32(16)
        appendUInt16(1) // PCM
        appendUInt16(2) // Stereo
        appendUInt32(UInt32(sampleRate))
        appendUInt32(UInt32(sampleRate * 4))
        appendUInt16(4)
        appendUInt16(16)
        data.append(contentsOf: "data".utf8)
        appendUInt32(UInt32(dataByteCount))

        var pcm = [Int16](repeating: 0, count: frameCount * 2)
        for i in 0..<frameCount {
            let l = max(-1.0, min(1.0, left[i]))
            let r = max(-1.0, min(1.0, right[i]))
            pcm[i * 2] = Int16(l * 32_760.0).littleEndian
            pcm[i * 2 + 1] = Int16(r * 32_760.0).littleEndian
        }
        pcm.withUnsafeBytes { data.append(contentsOf: $0) }
        return data
    }

    // MARK: - DSP Primitives

    struct NoiseRNG {
        private var state: UInt64
        init(seed: UInt64) { self.state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed }
        mutating func nextUnit() -> Double {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            z = z ^ (z >> 31)
            return Double(z >> 11) * (1.0 / 9_007_199_254_740_992.0) * 2.0 - 1.0
        }
    }

    struct PinkNoise {
        private var b0 = 0.0, b1 = 0.0, b2 = 0.0
        mutating func next(_ white: Double) -> Double {
            b0 = 0.99765 * b0 + white * 0.0990460
            b1 = 0.96300 * b1 + white * 0.2965164
            b2 = 0.57000 * b2 + white * 1.0526913
            return (b0 + b1 + b2 + white * 0.1848) * 0.24
        }
    }

    struct PhaseOsc {
        private var phase: Double = 0.0
        mutating func stepSin(freq: Double) -> Double {
            phase += twoPi * max(0.0, freq) * invSampleRate
            while phase >= twoPi { phase -= twoPi }
            return sin(phase)
        }
    }

    struct OnePoleFilter {
        private var lpState: Double = 0.0
        private var hpState: Double = 0.0
        mutating func lowPass(_ input: Double, cutoff: Double) -> Double {
            let fc = max(15.0, min(sampleRateDouble * 0.45, cutoff))
            let a = 1.0 - exp(-twoPi * fc * invSampleRate)
            lpState += a * (input - lpState)
            return lpState
        }
        mutating func highPass(_ input: Double, cutoff: Double) -> Double {
            let fc = max(15.0, min(sampleRateDouble * 0.45, cutoff))
            let a = 1.0 - exp(-twoPi * fc * invSampleRate)
            hpState += a * (input - hpState)
            return input - hpState
        }
    }

    struct BiquadFilter {
        enum Mode { case lowPass, bandPass }
        private var b0 = 1.0, b1 = 0.0, b2 = 0.0, a1 = 0.0, a2 = 0.0
        private var z1 = 0.0, z2 = 0.0

        mutating func configure(mode: Mode, freq: Double, q: Double) {
            let fc = max(25.0, min(sampleRateDouble * 0.45, freq))
            let safeQ = max(0.35, q)
            let w0 = twoPi * fc * invSampleRate
            let cosW0 = cos(w0)
            let alpha = sin(w0) / (2.0 * safeQ)
            let a0 = 1.0 + alpha
            switch mode {
            case .lowPass:
                b0 = ((1.0 - cosW0) * 0.5) / a0
                b1 = (1.0 - cosW0) / a0
                b2 = ((1.0 - cosW0) * 0.5) / a0
            case .bandPass:
                b0 = alpha / a0
                b1 = 0.0
                b2 = -alpha / a0
            }
            a1 = (-2.0 * cosW0) / a0
            a2 = (1.0 - alpha) / a0
        }

        mutating func process(_ x: Double) -> Double {
            let y = b0 * x + z1
            z1 = b1 * x - a1 * y + z2
            z2 = b2 * x - a2 * y
            return y
        }
    }
}
