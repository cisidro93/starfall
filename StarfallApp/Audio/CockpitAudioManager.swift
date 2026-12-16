import Foundation
import AVFoundation

@MainActor
final class CockpitAudioManager: ObservableObject {
    static let shared = CockpitAudioManager()

    @Published var isMuted: Bool = false

    private struct PlayerPool {
        var players: [AVAudioPlayer] = []
        let rates: [Float]
        let minInterval: TimeInterval
        private var nextIndex: Int = 0
        private var lastPlayTime: TimeInterval = 0.0

        init(rates: [Float], minInterval: TimeInterval) {
            self.rates = rates
            self.minInterval = minInterval
        }

        mutating func play() {
            guard !players.isEmpty else { return }
            if minInterval > 0.0 {
                let now = ProcessInfo.processInfo.systemUptime
                guard now - lastPlayTime >= minInterval else { return }
                lastPlayTime = now
            }
            let idx = nextIndex % players.count
            nextIndex += 1
            let player = players[idx]
            if !rates.isEmpty { player.rate = rates[idx % rates.count] }
            player.currentTime = 0
            player.play()
        }
    }

    // MARK: - Pooled & Dedicated One-Shot Players
    private var laserPool = PlayerPool(rates: [0.985, 1.015, 0.995, 1.025, 0.975, 1.005], minInterval: 0.11)
    private var cannonPool = PlayerPool(rates: [0.97, 1.02, 0.99, 1.035, 0.96, 1.01], minInterval: 0.0)
    private var shieldHitPool = PlayerPool(rates: [0.96, 1.05], minInterval: 0.18)
    private var explosionPool = PlayerPool(rates: [0.94, 1.06], minInterval: 0.0)
    private var uiTickPool = PlayerPool(rates: [0.985, 1.01, 1.03], minInterval: 0.035)

    private var lockPlayer: AVAudioPlayer?
    private var scoopPlayer: AVAudioPlayer?
    private var boostPlayer: AVAudioPlayer?
    private var fsdChargePlayer: AVAudioPlayer?
    private var hyperspaceBoomPlayer: AVAudioPlayer?
    private var hullWarningPlayer: AVAudioPlayer?
    private var uiConfirmPlayer: AVAudioPlayer?
    private var uiCancelPlayer: AVAudioPlayer?
    private var dockingClampPlayer: AVAudioPlayer?
    private var lastHullWarningPlayTime: TimeInterval = 0.0

    // MARK: - Continuous Stereo Ambience Loops
    private var cabinReactorPlayer: AVAudioPlayer?
    private var thrusterBurnPlayer: AVAudioPlayer?
    private var stationHangarPlayer: AVAudioPlayer?

    // MARK: - Dynamic Flight Audio & Session State
    private var lastFlightUpdateTime: TimeInterval = 0.0
    private var smoothedThrusterRate: Float = 0.65
    private var smoothedThrusterVolume: Float = 0.08
    private var smoothedDockBlend: Float = 0.0
    private var appliedThrusterRate: Float = -1.0
    private var appliedThrusterVolume: Float = -1.0
    private var appliedCabinVolume: Float = -1.0
    private var appliedHangarVolume: Float = -1.0
    private var lastIsDocked: Bool = false
    private var lastIsBoosting: Bool = false
    private var lastIsHyperspace: Bool = false
    private var isSessionInterrupted: Bool = false
    private var sessionObserverTokens: [NSObjectProtocol] = []

    private init() {
        configureAudioSession()
        buildSynthesizedSoundBank()
        registerAudioSessionObservers()
        applyAmbienceLevels(isHyperspace: false, force: true)
        startAmbienceLoopsIfEligible()
    }

    // MARK: - Public Mute & Dynamic Flight API

    func toggleMute() {
        isMuted.toggle()
        if isMuted {
            pauseAmbienceLoops()
            stopActiveLongEffects()
        } else {
            applyAmbienceLevels(isHyperspace: lastIsHyperspace, force: true)
            startAmbienceLoopsIfEligible()
        }
    }

    func updateFlightAudio(
        speedFraction: Float,
        throttle: Float,
        isBoosting: Bool,
        isDocked: Bool,
        isHyperspace: Bool
    ) {
        let now = ProcessInfo.processInfo.systemUptime
        let stateChanged = (isDocked != lastIsDocked) || (isBoosting != lastIsBoosting) || (isHyperspace != lastIsHyperspace)
        let dt = lastFlightUpdateTime > 0.0 ? (now - lastFlightUpdateTime) : 0.05
        if !stateChanged && dt < 0.05 { return }

        lastFlightUpdateTime = now
        lastIsDocked = isDocked
        lastIsBoosting = isBoosting
        lastIsHyperspace = isHyperspace

        let clampedSpeed = max(0.0, min(1.0, speedFraction))
        let clampedThrottle = max(0.0, min(1.0, throttle))
        let driveEnergy = max(clampedSpeed * 0.65 + clampedThrottle * 0.35, clampedThrottle * 0.85)

        let targetRate: Float
        let targetThrusterVol: Float
        if isDocked {
            targetRate = 0.65
            targetThrusterVol = 0.0
        } else if isHyperspace {
            targetRate = 1.78
            targetThrusterVol = 0.56
        } else if isBoosting {
            targetRate = 1.85
            targetThrusterVol = 0.78
        } else {
            targetRate = 0.65 + (1.55 - 0.65) * driveEnergy
            targetThrusterVol = 0.07 + 0.45 * driveEnergy
        }

        let stepDt = min(0.25, max(0.016, Float(dt)))
        let driveAlpha = min(1.0, stepDt * 7.5)
        let dockAlpha = min(1.0, stepDt * 3.2)

        smoothedThrusterRate += (targetRate - smoothedThrusterRate) * driveAlpha
        smoothedThrusterVolume += (targetThrusterVol - smoothedThrusterVolume) * driveAlpha
        smoothedDockBlend += ((isDocked ? 1.0 : 0.0) - smoothedDockBlend) * dockAlpha

        guard !isMuted, !isSessionInterrupted else { return }
        startAmbienceLoopsIfEligible()
        applyAmbienceLevels(isHyperspace: isHyperspace, force: false)
    }

    // MARK: - Weapons, Combat & Avionics Playback

    func playLaserPulse() { guard !isMuted, !isSessionInterrupted else { return }; laserPool.play() }
    func playCannonBurst() { guard !isMuted, !isSessionInterrupted else { return }; cannonPool.play() }
    func playTargetLock() { playOneShot(lockPlayer) }
    func playTractorScoop() { playOneShot(scoopPlayer) }
    func playBoostSurge() { playOneShot(boostPlayer) }
    func playFSDCharge() { playOneShot(fsdChargePlayer) }
    func playHyperspaceBoom() { playOneShot(hyperspaceBoomPlayer) }
    func playShieldHit() { guard !isMuted, !isSessionInterrupted else { return }; shieldHitPool.play() }
    func playExplosion() { guard !isMuted, !isSessionInterrupted else { return }; explosionPool.play() }
    func playUINavTick() { guard !isMuted, !isSessionInterrupted else { return }; uiTickPool.play() }
    func playUIConfirm() { playOneShot(uiConfirmPlayer) }
    func playUICancel() { playOneShot(uiCancelPlayer) }
    func playDockingClamp() { playOneShot(dockingClampPlayer) }

    func playHullWarning() {
        guard !isMuted, !isSessionInterrupted else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastHullWarningPlayTime >= 0.45 else { return }
        lastHullWarningPlayTime = now
        playOneShot(hullWarningPlayer)
    }

    // MARK: - Audio Session & Interruption Lifecycle

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
    }

    private func registerAudioSessionObservers() {
        let center = NotificationCenter.default
        let session = AVAudioSession.sharedInstance()

        let interruptionToken = center.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: session,
            queue: .main
        ) { [weak self] notification in
            let typeRaw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let optionsRaw = notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt
            guard let manager = self else { return }
            Task { @MainActor in
                manager.handleAudioInterruption(typeRaw: typeRaw, optionsRaw: optionsRaw)
            }
        }

        let routeToken = center.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: session,
            queue: .main
        ) { [weak self] notification in
            let reasonRaw = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
            guard let manager = self else { return }
            Task { @MainActor in
                manager.handleRouteChange(reasonRaw: reasonRaw)
            }
        }

        let resetToken = center.addObserver(
            forName: AVAudioSession.mediaServicesWereResetNotification,
            object: session,
            queue: .main
        ) { [weak self] _ in
            guard let manager = self else { return }
            Task { @MainActor in
                manager.handleMediaServicesReset()
            }
        }

        sessionObserverTokens = [interruptionToken, routeToken, resetToken]
    }

    private func handleAudioInterruption(typeRaw: UInt?, optionsRaw: UInt?) {
        guard let typeRaw, let type = AVAudioSession.InterruptionType(rawValue: typeRaw) else { return }
        switch type {
        case .began:
            isSessionInterrupted = true
            pauseAmbienceLoops()
        case .ended:
            isSessionInterrupted = false
            configureAudioSession()
            let shouldResume = optionsRaw.map {
                AVAudioSession.InterruptionOptions(rawValue: $0).contains(.shouldResume)
            } ?? true
            if shouldResume && !isMuted {
                applyAmbienceLevels(isHyperspace: lastIsHyperspace, force: true)
                startAmbienceLoopsIfEligible()
            }
        @unknown default:
            break
        }
    }

    private func handleRouteChange(reasonRaw: UInt?) {
        guard !isMuted, !isSessionInterrupted else { return }
        guard let reasonRaw, let reason = AVAudioSession.RouteChangeReason(rawValue: reasonRaw) else { return }
        switch reason {
        case .newDeviceAvailable, .oldDeviceUnavailable, .categoryChange, .override:
            configureAudioSession()
            applyAmbienceLevels(isHyperspace: lastIsHyperspace, force: true)
            startAmbienceLoopsIfEligible()
        default:
            break
        }
    }

    private func handleMediaServicesReset() {
        isSessionInterrupted = false
        configureAudioSession()
        pauseAmbienceLoops()
        buildSynthesizedSoundBank()
        applyAmbienceLevels(isHyperspace: lastIsHyperspace, force: true)
        startAmbienceLoopsIfEligible()
    }

    // MARK: - Sound Bank Assembly

    private func buildSynthesizedSoundBank() {
        laserPool.players = makePoolPlayers(variants: StarfallSoundSynth.makePulseLaserVariants(), copies: 2)
        cannonPool.players = makePoolPlayers(variants: StarfallSoundSynth.makeCannonBurstVariants(), copies: 2)
        shieldHitPool.players = makePoolPlayers(variants: [StarfallSoundSynth.makeShieldHit()], copies: 2)
        explosionPool.players = makePoolPlayers(variants: [StarfallSoundSynth.makeExplosion()], copies: 2)
        uiTickPool.players = makePoolPlayers(variants: [StarfallSoundSynth.makeUINavTick()], copies: 3)

        lockPlayer = makePlayer(data: StarfallSoundSynth.makeTargetLock())
        scoopPlayer = makePlayer(data: StarfallSoundSynth.makeTractorScoop())
        boostPlayer = makePlayer(data: StarfallSoundSynth.makeBoostSurge())
        fsdChargePlayer = makePlayer(data: StarfallSoundSynth.makeTransitDriveCharge())
        hyperspaceBoomPlayer = makePlayer(data: StarfallSoundSynth.makeTransitArrivalBoom())
        hullWarningPlayer = makePlayer(data: StarfallSoundSynth.makeHullWarning())
        uiConfirmPlayer = makePlayer(data: StarfallSoundSynth.makeUIConfirm())
        uiCancelPlayer = makePlayer(data: StarfallSoundSynth.makeUICancel())
        dockingClampPlayer = makePlayer(data: StarfallSoundSynth.makeDockingClamp())

        cabinReactorPlayer = makePlayer(data: StarfallSoundSynth.makeCabinReactorLoop(), loops: -1, volume: 0.36)
        thrusterBurnPlayer = makePlayer(data: StarfallSoundSynth.makeThrusterBurnLoop(), enableRate: true, loops: -1, volume: 0.08)
        thrusterBurnPlayer?.rate = 0.65
        stationHangarPlayer = makePlayer(data: StarfallSoundSynth.makeStationHangarLoop(), loops: -1, volume: 0.0)
    }

    private func makePoolPlayers(variants: [Data], copies: Int) -> [AVAudioPlayer] {
        var result: [AVAudioPlayer] = []
        result.reserveCapacity(variants.count * copies)
        for _ in 0..<copies {
            for data in variants {
                if let player = makePlayer(data: data, enableRate: true) { result.append(player) }
            }
        }
        return result
    }

    private func makePlayer(data: Data, enableRate: Bool = false, loops: Int = 0, volume: Float = 1.0) -> AVAudioPlayer? {
        guard let player = try? AVAudioPlayer(data: data) else { return nil }
        player.enableRate = enableRate
        player.numberOfLoops = loops
        player.volume = max(0.0, min(1.0, volume))
        player.prepareToPlay()
        return player
    }

    // MARK: - Playback Helpers

    private func playOneShot(_ player: AVAudioPlayer?) {
        guard !isMuted, !isSessionInterrupted, let player else { return }
        player.currentTime = 0
        player.play()
    }

    private func startAmbienceLoopsIfEligible() {
        guard !isMuted, !isSessionInterrupted else { return }
        for player in [cabinReactorPlayer, thrusterBurnPlayer, stationHangarPlayer] {
            if let player, !player.isPlaying { player.play() }
        }
    }

    private func pauseAmbienceLoops() {
        cabinReactorPlayer?.pause()
        thrusterBurnPlayer?.pause()
        stationHangarPlayer?.pause()
    }

    private func stopActiveLongEffects() {
        fsdChargePlayer?.stop()
        boostPlayer?.stop()
        dockingClampPlayer?.stop()
        hullWarningPlayer?.stop()
    }

    private func applyAmbienceLevels(isHyperspace: Bool, force: Bool) {
        let rate = max(0.5, min(2.0, smoothedThrusterRate))
        let thrusterVol = max(0.0, min(1.0, smoothedThrusterVolume))
        let cabinVol = max(0.0, min(1.0, (1.0 - smoothedDockBlend) * (isHyperspace ? 0.52 : 0.36)))
        let hangarVol = max(0.0, min(1.0, smoothedDockBlend * 0.44))

        applyIfChanged(&appliedThrusterRate, target: rate, force: force) { thrusterBurnPlayer?.rate = $0 }
        applyIfChanged(&appliedThrusterVolume, target: thrusterVol, force: force) { thrusterBurnPlayer?.volume = $0 }
        applyIfChanged(&appliedCabinVolume, target: cabinVol, force: force) { cabinReactorPlayer?.volume = $0 }
        applyIfChanged(&appliedHangarVolume, target: hangarVol, force: force) { stationHangarPlayer?.volume = $0 }
    }

    private func applyIfChanged(_ cached: inout Float, target: Float, force: Bool, setter: (Float) -> Void) {
        guard force || abs(target - cached) >= 0.004 else { return }
        setter(target)
        cached = target
    }
}
