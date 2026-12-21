import Foundation
import AVFoundation

/// Pre-rendered stereo WAV sound bank built off `@MainActor`.
private struct SynthesizedSoundBank: Sendable {
    let laserVariants: [Data]
    let cannonVariants: [Data]
    let shieldHit: Data
    let shieldCollapse: Data
    let shieldOnline: Data
    let hitConfirmShield: Data
    let hitConfirmHull: Data
    let weaponDryClick: Data
    let explosion: Data
    let asteroidCrack: Data
    let asteroidShatter: Data
    let hullCreak: Data
    let uiNavTick: Data
    let uiConfirm: Data
    let uiCancel: Data
    let avionicsOn: Data
    let avionicsOff: Data
    let pipTicks: [Data]
    let radioSquelch: Data
    let targetLock: Data
    let tractorScoop: Data
    let boostSurge: Data
    let transitCharge: Data
    let transitBoom: Data
    let hullWarning: Data
    let dockingClamp: Data
    let cabinReactorLoop: Data
    let thrusterBurnLoop: Data
    let stationHangarLoop: Data
    let transitTunnelLoop: Data
    let explorationMusicLoop: Data
    let combatMusicLoop: Data

    nonisolated static func synthesizeAll() -> SynthesizedSoundBank {
        SynthesizedSoundBank(
            laserVariants: StarfallSoundSynth.makePulseLaserVariants(),
            cannonVariants: StarfallSoundSynth.makeCannonBurstVariants(),
            shieldHit: StarfallSoundSynth.makeShieldHit(),
            shieldCollapse: StarfallSoundFoleySynth.makeShieldCollapse(),
            shieldOnline: StarfallSoundFoleySynth.makeShieldOnline(),
            hitConfirmShield: StarfallSoundFoleySynth.makeHitConfirm(shieldHit: true),
            hitConfirmHull: StarfallSoundFoleySynth.makeHitConfirm(shieldHit: false),
            weaponDryClick: StarfallSoundFoleySynth.makeWeaponDryClick(),
            explosion: StarfallSoundSynth.makeExplosion(),
            asteroidCrack: StarfallSoundFoleySynth.makeAsteroidCrack(),
            asteroidShatter: StarfallSoundFoleySynth.makeAsteroidShatter(),
            hullCreak: StarfallSoundFoleySynth.makeHullCreak(),
            uiNavTick: StarfallSoundSynth.makeUINavTick(),
            uiConfirm: StarfallSoundSynth.makeUIConfirm(),
            uiCancel: StarfallSoundSynth.makeUICancel(),
            avionicsOn: StarfallSoundFoleySynth.makeAvionicsToggle(enabled: true),
            avionicsOff: StarfallSoundFoleySynth.makeAvionicsToggle(enabled: false),
            pipTicks: (0..<4).map { StarfallSoundFoleySynth.makePipTick(step: $0) },
            radioSquelch: StarfallSoundFoleySynth.makeRadioSquelch(),
            targetLock: StarfallSoundSynth.makeTargetLock(),
            tractorScoop: StarfallSoundSynth.makeTractorScoop(),
            boostSurge: StarfallSoundSynth.makeBoostSurge(),
            transitCharge: StarfallSoundFoleySynth.makeTransitDriveChargeLong(),
            transitBoom: StarfallSoundSynth.makeTransitArrivalBoom(),
            hullWarning: StarfallSoundSynth.makeHullWarning(),
            dockingClamp: StarfallSoundSynth.makeDockingClamp(),
            cabinReactorLoop: StarfallSoundSynth.makeCabinReactorLoop(),
            thrusterBurnLoop: StarfallSoundSynth.makeThrusterBurnLoop(),
            stationHangarLoop: StarfallSoundSynth.makeStationHangarLoop(),
            transitTunnelLoop: StarfallSoundFoleySynth.makePhaseTransitTunnelLoop(),
            explorationMusicLoop: StarfallSoundFoleySynth.makeExplorationUnderscoreLoop(),
            combatMusicLoop: StarfallSoundFoleySynth.makeCombatTensionLoop()
        )
    }
}

@MainActor
final class CockpitAudioManager: ObservableObject {
    static let shared = CockpitAudioManager()

    @Published var isMuted: Bool = false {
        didSet {
            if mixSettings.isMuted != isMuted {
                mixSettings.isMuted = isMuted
                mixSettings.save()
            }
            if isMuted {
                pauseAllLoops()
                stopActiveLongEffects()
            } else {
                applyLoopLevels(force: true)
            }
        }
    }

    @Published var mixSettings: AudioMixSettings = AudioMixSettings.load() {
        didSet {
            if isMuted != mixSettings.isMuted {
                isMuted = mixSettings.isMuted
            }
            mixSettings.save()
            if mixSettings.isMuted {
                pauseAllLoops()
                stopActiveLongEffects()
            } else {
                applyLoopLevels(force: true)
            }
        }
    }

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

        mutating func play(volume: Float = 1.0) {
            guard !players.isEmpty, volume > 0.002 else { return }
            if minInterval > 0.0 {
                let now = ProcessInfo.processInfo.systemUptime
                guard now - lastPlayTime >= minInterval else { return }
                lastPlayTime = now
            }
            let idx = nextIndex % players.count
            nextIndex += 1
            let player = players[idx]
            if !rates.isEmpty { player.rate = rates[idx % rates.count] }
            player.volume = max(0.0, min(1.0, volume))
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
    private var hitShieldPool = PlayerPool(rates: [0.97, 1.04], minInterval: 0.085)
    private var hitHullPool = PlayerPool(rates: [0.94, 1.03], minInterval: 0.085)
    private var dryClickPool = PlayerPool(rates: [0.98, 1.02], minInterval: 0.18)

    private var lockPlayer: AVAudioPlayer?
    private var scoopPlayer: AVAudioPlayer?
    private var boostPlayer: AVAudioPlayer?
    private var fsdChargePlayer: AVAudioPlayer?
    private var hyperspaceBoomPlayer: AVAudioPlayer?
    private var hullWarningPlayer: AVAudioPlayer?
    private var shieldCollapsePlayer: AVAudioPlayer?
    private var shieldOnlinePlayer: AVAudioPlayer?
    private var asteroidCrackPlayer: AVAudioPlayer?
    private var asteroidShatterPlayer: AVAudioPlayer?
    private var hullCreakPlayer: AVAudioPlayer?
    private var avionicsOnPlayer: AVAudioPlayer?
    private var avionicsOffPlayer: AVAudioPlayer?
    private var pipTickPlayers: [AVAudioPlayer] = []
    private var radioSquelchPlayer: AVAudioPlayer?
    private var uiConfirmPlayer: AVAudioPlayer?
    private var uiCancelPlayer: AVAudioPlayer?
    private var dockingClampPlayer: AVAudioPlayer?

    private var lastHullWarningPlayTime: TimeInterval = 0.0
    private var lastHullCreakPlayTime: TimeInterval = 0.0
    private var lastSquelchPlayTime: TimeInterval = 0.0

    // MARK: - Continuous Stereo Ambience & Adaptive Music Loops
    private var cabinReactorPlayer: AVAudioPlayer?
    private var thrusterBurnPlayer: AVAudioPlayer?
    private var stationHangarPlayer: AVAudioPlayer?
    private var transitTunnelPlayer: AVAudioPlayer?
    private var explorationMusicPlayer: AVAudioPlayer?
    private var combatMusicPlayer: AVAudioPlayer?

    // MARK: - Dynamic Flight Audio & Ducking State
    private var isBankReady: Bool = false
    private var isSynthesizing: Bool = false
    private var lastFlightUpdateTime: TimeInterval = 0.0
    private var smoothedThrusterRate: Float = 0.68
    private var smoothedThrusterVolume: Float = 0.08
    private var smoothedDockBlend: Float = 0.0
    private var smoothedChaseBlend: Float = 0.0
    private var smoothedTransitBlend: Float = 0.0
    private var smoothedCombatBlend: Float = 0.0
    private var duckLevel: Float = 0.0 // 0 = normal, 1 = ducked
    private var duckHoldUntil: TimeInterval = 0.0
    private var activeProfile: HullAudioProfile = .profile(for: "sf1v_kestrel")

    private var appliedThrusterRate: Float = -1.0
    private var appliedThrusterVolume: Float = -1.0
    private var appliedCabinVolume: Float = -1.0
    private var appliedHangarVolume: Float = -1.0
    private var appliedTransitVolume: Float = -1.0
    private var appliedExploreVolume: Float = -1.0
    private var appliedCombatVolume: Float = -1.0

    private var lastIsDocked: Bool = false
    private var lastIsBoosting: Bool = false
    private var lastIsHyperspace: Bool = false
    private var isSessionInterrupted: Bool = false
    private var sessionObserverTokens: [NSObjectProtocol] = []

    private init() {
        isMuted = mixSettings.isMuted
        configureAudioSession()
        registerAudioSessionObservers()
        buildSoundBankAsync()
    }

    // MARK: - Public Mute & Dynamic Flight API

    func toggleMute() {
        isMuted.toggle()
    }

    func updateFlightAudio(
        speedFraction: Float,
        throttle: Float,
        isBoosting: Bool,
        isDocked: Bool,
        isHyperspace: Bool,
        hullID: String = "sf1v_kestrel",
        isChaseCam: Bool = false,
        isInCombat: Bool = false,
        localGForce: Float = 0.0,
        stationDistance: Double = 900.0
    ) {
        let now = ProcessInfo.processInfo.systemUptime
        let stateChanged = (isDocked != lastIsDocked) || (isBoosting != lastIsBoosting) || (isHyperspace != lastIsHyperspace)
        let dt = lastFlightUpdateTime > 0.0 ? (now - lastFlightUpdateTime) : 0.05
        if !stateChanged && dt < 0.05 { return }

        lastFlightUpdateTime = now
        lastIsDocked = isDocked
        lastIsBoosting = isBoosting
        lastIsHyperspace = isHyperspace

        if activeProfile.hullID != hullID {
            activeProfile = .profile(for: hullID)
        }

        let clampedSpeed = max(0.0, min(1.0, speedFraction))
        let clampedThrottle = max(0.0, min(1.0, abs(throttle)))
        let driveEnergy = max(clampedSpeed * 0.65 + clampedThrottle * 0.35, clampedThrottle * 0.85)

        let targetRate: Float
        let targetThrusterVol: Float
        if isDocked {
            targetRate = activeProfile.baseThrusterRate
            targetThrusterVol = 0.0
        } else if isHyperspace {
            targetRate = min(2.0, activeProfile.boostRate * 0.94)
            targetThrusterVol = activeProfile.thrusterGain * 0.95
        } else if isBoosting {
            targetRate = min(2.0, activeProfile.boostRate)
            targetThrusterVol = min(0.88, activeProfile.thrusterGain * 1.48)
        } else {
            targetRate = activeProfile.baseThrusterRate + (activeProfile.maxThrusterRate - activeProfile.baseThrusterRate) * driveEnergy
            targetThrusterVol = 0.06 + activeProfile.thrusterGain * 0.86 * driveEnergy
        }

        let stepDt = min(0.25, max(0.016, Float(dt)))
        let driveAlpha = min(1.0, stepDt * 7.5)
        let slowAlpha = min(1.0, stepDt * 2.8)
        let musicAlpha = min(1.0, stepDt * 1.4)

        smoothedThrusterRate += (targetRate - smoothedThrusterRate) * driveAlpha
        smoothedThrusterVolume += (targetThrusterVol - smoothedThrusterVolume) * driveAlpha
        smoothedDockBlend += ((isDocked ? 1.0 : 0.0) - smoothedDockBlend) * slowAlpha
        smoothedChaseBlend += ((isChaseCam ? 1.0 : 0.0) - smoothedChaseBlend) * driveAlpha
        smoothedTransitBlend += ((isHyperspace ? 1.0 : 0.0) - smoothedTransitBlend) * min(1.0, stepDt * 4.5)
        smoothedCombatBlend += ((isInCombat && !isDocked ? 1.0 : 0.0) - smoothedCombatBlend) * musicAlpha

        let targetDuck: Float = now < duckHoldUntil ? 1.0 : 0.0
        let duckAlpha = targetDuck > duckLevel ? min(1.0, stepDt * 8.0) : min(1.0, stepDt * 2.2)
        duckLevel += (targetDuck - duckLevel) * duckAlpha

        if !isDocked && !isHyperspace && localGForce > 3.6 && now - lastHullCreakPlayTime >= 1.8 {
            lastHullCreakPlayTime = now
            playOneShot(hullCreakPlayer, volume: mixSettings.effectiveSFX * min(0.85, 0.35 + (localGForce - 3.6) * 0.14))
        }

        guard isBankReady, !isMuted, !isSessionInterrupted else { return }
        _ = stationDistance // Reserved for Sprint 2 spatial dock beacon
        applyLoopLevels(force: false)
    }

    // MARK: - Weapons, Combat, Mining & Avionics Playback

    func playLaserPulse() { guard canPlay else { return }; laserPool.play(volume: mixSettings.effectiveSFX) }
    func playCannonBurst() { guard canPlay else { return }; cannonPool.play(volume: mixSettings.effectiveSFX) }
    func playWeaponDryClick() { guard canPlay else { return }; dryClickPool.play(volume: mixSettings.effectiveSFX * 0.85) }
    func playHitConfirm(shieldHit: Bool) {
        guard canPlay else { return }
        if shieldHit {
            hitShieldPool.play(volume: mixSettings.effectiveSFX * 0.72)
        } else {
            hitHullPool.play(volume: mixSettings.effectiveSFX * 0.76)
        }
    }
    func playTargetLock() { playOneShot(lockPlayer, volume: mixSettings.effectiveUI) }
    func playTractorScoop() { playOneShot(scoopPlayer, volume: mixSettings.effectiveSFX) }
    func playBoostSurge() {
        guard canPlay, let boostPlayer else { return }
        boostPlayer.rate = max(0.75, min(1.25, activeProfile.boostRateMultiplier))
        boostPlayer.volume = mixSettings.effectiveSFX
        boostPlayer.currentTime = 0
        boostPlayer.play()
    }
    func playFSDCharge() {
        triggerDuck(duration: 2.3)
        playOneShot(fsdChargePlayer, volume: mixSettings.effectiveSFX)
    }
    func playHyperspaceBoom() {
        triggerDuck(duration: 1.1)
        playOneShot(hyperspaceBoomPlayer, volume: mixSettings.effectiveSFX)
    }
    func playShieldHit() { guard canPlay else { return }; shieldHitPool.play(volume: mixSettings.effectiveSFX) }
    func playShieldCollapse() {
        triggerDuck(duration: 0.9)
        playOneShot(shieldCollapsePlayer, volume: mixSettings.effectiveSFX)
    }
    func playShieldOnline() { playOneShot(shieldOnlinePlayer, volume: mixSettings.effectiveUI * 0.9) }
    func playExplosion() { playExplosion(distanceMetres: 150.0) }
    func playExplosion(distanceMetres: Double) {
        guard canPlay else { return }
        let atten = Float(max(0.22, min(1.0, 260.0 / max(180.0, distanceMetres))))
        explosionPool.play(volume: mixSettings.effectiveSFX * atten)
    }
    func playAsteroidCrack() { playOneShot(asteroidCrackPlayer, volume: mixSettings.effectiveSFX * 0.92) }
    func playAsteroidShatter() { playOneShot(asteroidShatterPlayer, volume: mixSettings.effectiveSFX) }
    func playAvionicsToggle(enabled: Bool) {
        playOneShot(enabled ? avionicsOnPlayer : avionicsOffPlayer, volume: mixSettings.effectiveUI * 0.9)
    }
    func playPipTick(step: Int) {
        guard canPlay, !pipTickPlayers.isEmpty else { return }
        let idx = max(0, min(pipTickPlayers.count - 1, step))
        playOneShot(pipTickPlayers[idx], volume: mixSettings.effectiveUI * 0.85)
    }
    func playRadioSquelch() {
        guard canPlay else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastSquelchPlayTime >= 0.8 else { return }
        lastSquelchPlayTime = now
        triggerDuck(duration: 1.2)
        playOneShot(radioSquelchPlayer, volume: mixSettings.effectiveComms * 0.72)
    }
    func playUINavTick() { guard canPlay else { return }; uiTickPool.play(volume: mixSettings.effectiveUI * 0.85) }
    func playUIConfirm() { playOneShot(uiConfirmPlayer, volume: mixSettings.effectiveUI) }
    func playUICancel() { playOneShot(uiCancelPlayer, volume: mixSettings.effectiveUI) }
    func playDockingClamp() {
        triggerDuck(duration: 1.2)
        playOneShot(dockingClampPlayer, volume: mixSettings.effectiveSFX)
    }
    func playHullWarning() {
        guard canPlay else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastHullWarningPlayTime >= 0.45 else { return }
        lastHullWarningPlayTime = now
        triggerDuck(duration: 0.75)
        playOneShot(hullWarningPlayer, volume: mixSettings.effectiveSFX)
    }

    private var canPlay: Bool { isBankReady && !isMuted && !isSessionInterrupted }

    private func triggerDuck(duration: TimeInterval) {
        let target = ProcessInfo.processInfo.systemUptime + duration
        if target > duckHoldUntil { duckHoldUntil = target }
    }

    // MARK: - Audio Session & Interruption Lifecycle

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? session.setPreferredSampleRate(44_100)
        try? session.setPreferredIOBufferDuration(0.008)
        try? session.setActive(true)
    }

    private func registerAudioSessionObservers() {
        let center = NotificationCenter.default
        let session = AVAudioSession.sharedInstance()

        let interruptionToken = center.addObserver(forName: AVAudioSession.interruptionNotification, object: session, queue: .main) { [weak self] notification in
            let typeRaw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let optionsRaw = notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt
            guard let manager = self else { return }
            Task { @MainActor in manager.handleAudioInterruption(typeRaw: typeRaw, optionsRaw: optionsRaw) }
        }
        let routeToken = center.addObserver(forName: AVAudioSession.routeChangeNotification, object: session, queue: .main) { [weak self] notification in
            let reasonRaw = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
            guard let manager = self else { return }
            Task { @MainActor in manager.handleRouteChange(reasonRaw: reasonRaw) }
        }
        let resetToken = center.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: session, queue: .main) { [weak self] _ in
            guard let manager = self else { return }
            Task { @MainActor in manager.handleMediaServicesReset() }
        }
        sessionObserverTokens = [interruptionToken, routeToken, resetToken]
    }

    private func handleAudioInterruption(typeRaw: UInt?, optionsRaw: UInt?) {
        guard let typeRaw, let type = AVAudioSession.InterruptionType(rawValue: typeRaw) else { return }
        switch type {
        case .began:
            isSessionInterrupted = true
            pauseAllLoops()
        case .ended:
            isSessionInterrupted = false
            configureAudioSession()
            let shouldResume = optionsRaw.map { AVAudioSession.InterruptionOptions(rawValue: $0).contains(.shouldResume) } ?? true
            if shouldResume && !isMuted { applyLoopLevels(force: true) }
        @unknown default:
            break
        }
    }

    private func handleRouteChange(reasonRaw: UInt?) {
        guard !isMuted, !isSessionInterrupted, let reasonRaw, let reason = AVAudioSession.RouteChangeReason(rawValue: reasonRaw) else { return }
        if reason == .newDeviceAvailable || reason == .oldDeviceUnavailable || reason == .categoryChange || reason == .override {
            configureAudioSession()
            applyLoopLevels(force: true)
        }
    }

    private func handleMediaServicesReset() {
        isSessionInterrupted = false
        isBankReady = false
        configureAudioSession()
        pauseAllLoops()
        buildSoundBankAsync()
    }

    // MARK: - Background Sound Bank Assembly (Zero Main-Thread Hitch)

    private func buildSoundBankAsync() {
        guard !isSynthesizing else { return }
        isSynthesizing = true
        Task.detached(priority: .userInitiated) {
            let bank = SynthesizedSoundBank.synthesizeAll()
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.attachSoundBank(bank)
                self.isSynthesizing = false
            }
        }
    }

    private func attachSoundBank(_ bank: SynthesizedSoundBank) {
        laserPool.players = makePoolPlayers(variants: bank.laserVariants, copies: 2)
        cannonPool.players = makePoolPlayers(variants: bank.cannonVariants, copies: 2)
        shieldHitPool.players = makePoolPlayers(variants: [bank.shieldHit], copies: 2)
        explosionPool.players = makePoolPlayers(variants: [bank.explosion], copies: 2)
        uiTickPool.players = makePoolPlayers(variants: [bank.uiNavTick], copies: 3)
        hitShieldPool.players = makePoolPlayers(variants: [bank.hitConfirmShield], copies: 2)
        hitHullPool.players = makePoolPlayers(variants: [bank.hitConfirmHull], copies: 2)
        dryClickPool.players = makePoolPlayers(variants: [bank.weaponDryClick], copies: 2)

        lockPlayer = makePlayer(data: bank.targetLock)
        scoopPlayer = makePlayer(data: bank.tractorScoop)
        boostPlayer = makePlayer(data: bank.boostSurge, enableRate: true)
        fsdChargePlayer = makePlayer(data: bank.transitCharge)
        hyperspaceBoomPlayer = makePlayer(data: bank.transitBoom)
        hullWarningPlayer = makePlayer(data: bank.hullWarning)
        shieldCollapsePlayer = makePlayer(data: bank.shieldCollapse)
        shieldOnlinePlayer = makePlayer(data: bank.shieldOnline)
        asteroidCrackPlayer = makePlayer(data: bank.asteroidCrack)
        asteroidShatterPlayer = makePlayer(data: bank.asteroidShatter)
        hullCreakPlayer = makePlayer(data: bank.hullCreak)
        avionicsOnPlayer = makePlayer(data: bank.avionicsOn)
        avionicsOffPlayer = makePlayer(data: bank.avionicsOff)
        pipTickPlayers = bank.pipTicks.compactMap { makePlayer(data: $0) }
        radioSquelchPlayer = makePlayer(data: bank.radioSquelch)
        uiConfirmPlayer = makePlayer(data: bank.uiConfirm)
        uiCancelPlayer = makePlayer(data: bank.uiCancel)
        dockingClampPlayer = makePlayer(data: bank.dockingClamp)

        cabinReactorPlayer = makePlayer(data: bank.cabinReactorLoop, loops: -1, volume: 0.0)
        thrusterBurnPlayer = makePlayer(data: bank.thrusterBurnLoop, enableRate: true, loops: -1, volume: 0.0)
        stationHangarPlayer = makePlayer(data: bank.stationHangarLoop, loops: -1, volume: 0.0)
        transitTunnelPlayer = makePlayer(data: bank.transitTunnelLoop, loops: -1, volume: 0.0)
        explorationMusicPlayer = makePlayer(data: bank.explorationMusicLoop, loops: -1, volume: 0.0)
        combatMusicPlayer = makePlayer(data: bank.combatMusicLoop, loops: -1, volume: 0.0)

        isBankReady = true
        if !isMuted && !isSessionInterrupted {
            applyLoopLevels(force: true)
        }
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

    // MARK: - Loop & One-Shot Helpers (Pause Silent Loops)

    private func playOneShot(_ player: AVAudioPlayer?, volume: Float) {
        guard canPlay, let player, volume > 0.002 else { return }
        player.volume = max(0.0, min(1.0, volume))
        player.currentTime = 0
        player.play()
    }

    private func pauseAllLoops() {
        cabinReactorPlayer?.pause()
        thrusterBurnPlayer?.pause()
        stationHangarPlayer?.pause()
        transitTunnelPlayer?.pause()
        explorationMusicPlayer?.pause()
        combatMusicPlayer?.pause()
    }

    private func stopActiveLongEffects() {
        fsdChargePlayer?.stop()
        boostPlayer?.stop()
        dockingClampPlayer?.stop()
        hullWarningPlayer?.stop()
        shieldCollapsePlayer?.stop()
    }

    private func applyLoopLevels(force: Bool) {
        let ambBus = mixSettings.effectiveAmbience * (1.0 - 0.30 * duckLevel)
        let musicBus = mixSettings.effectiveMusic * (1.0 - 0.45 * duckLevel)

        let chaseMult: Float = 1.0 + (activeProfile.chaseExteriorBoost - 1.0) * smoothedChaseBlend
        let cabinPersp: Float = 1.0 - 0.45 * smoothedChaseBlend

        let rate = max(0.5, min(2.0, smoothedThrusterRate))
        let thrusterVol = min(1.0, smoothedThrusterVolume * chaseMult * ambBus)
        let cabinVol = min(1.0, (1.0 - smoothedDockBlend) * activeProfile.cabinGain * cabinPersp * (smoothedTransitBlend > 0.05 ? 1.2 : 1.0) * ambBus)
        let hangarVol = min(1.0, smoothedDockBlend * 0.44 * ambBus)
        let transitVol = min(1.0, smoothedTransitBlend * 0.62 * ambBus)

        let dockMusicScale: Float = 1.0 - 0.55 * smoothedDockBlend
        let exploreVol = min(1.0, (1.0 - smoothedCombatBlend * 0.85) * (1.0 - smoothedTransitBlend * 0.65) * dockMusicScale * 0.42 * musicBus)
        let combatVol = min(1.0, smoothedCombatBlend * (1.0 - smoothedTransitBlend * 0.8) * 0.54 * musicBus)

        applyIfChanged(&appliedThrusterRate, target: rate, force: force) { thrusterBurnPlayer?.rate = $0 }
        updateLoopPlayer(thrusterBurnPlayer, cached: &appliedThrusterVolume, target: thrusterVol, force: force)
        updateLoopPlayer(cabinReactorPlayer, cached: &appliedCabinVolume, target: cabinVol, force: force)
        updateLoopPlayer(stationHangarPlayer, cached: &appliedHangarVolume, target: hangarVol, force: force)
        updateLoopPlayer(transitTunnelPlayer, cached: &appliedTransitVolume, target: transitVol, force: force)
        updateLoopPlayer(explorationMusicPlayer, cached: &appliedExploreVolume, target: exploreVol, force: force)
        updateLoopPlayer(combatMusicPlayer, cached: &appliedCombatVolume, target: combatVol, force: force)
    }

    private func updateLoopPlayer(_ player: AVAudioPlayer?, cached: inout Float, target: Float, force: Bool) {
        guard let player else { return }
        if target < 0.002 {
            if player.isPlaying { player.pause() }
            cached = 0.0
            return
        }
        applyIfChanged(&cached, target: target, force: force) { player.volume = $0 }
        if !player.isPlaying { player.play() }
    }

    private func applyIfChanged(_ cached: inout Float, target: Float, force: Bool, setter: (Float) -> Void) {
        guard force || abs(target - cached) >= 0.004 else { return }
        setter(target)
        cached = target
    }
}
