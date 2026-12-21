import Foundation
import CoreHaptics
import GameController

/// Drives `GCDeviceHaptics` / `CHHapticEngine` controller rumble on DualSense, Xbox,
/// and MFi pads where UIKit Taptic feedback is unavailable on iPad.
@MainActor
final class ControllerHapticsManager {
    static let shared = ControllerHapticsManager()

    private var engine: CHHapticEngine?
    private weak var attachedController: GCController?
    private var lastLaserHaptic: TimeInterval = 0.0
    private var lastHitHaptic: TimeInterval = 0.0

    private init() {}

    func attach(controller: GCController?) {
        guard controller !== attachedController else { return }
        stopEngine()
        attachedController = controller

        guard let haptics = controller?.haptics,
              let newEngine = haptics.createEngine(withLocality: .default) else {
            return
        }

        newEngine.isAutoShutdownEnabled = true
        newEngine.resetHandler = { [weak self] in
            Task { @MainActor in
                try? self?.engine?.start()
            }
        }
        newEngine.stoppedHandler = { _ in }
        try? newEngine.start()
        engine = newEngine
    }

    private func stopEngine() {
        engine?.stop(completionHandler: nil)
        engine = nil
    }

    // MARK: - Gameplay Rumble Events

    func playLaserPulse() {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastLaserHaptic >= 0.14 else { return }
        lastLaserHaptic = now
        playTransient(intensity: 0.28, sharpness: 0.72)
    }

    func playCannonThump() {
        playTransient(intensity: 0.46, sharpness: 0.58)
    }

    func playShieldHit() {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastHitHaptic >= 0.14 else { return }
        lastHitHaptic = now
        playTransient(intensity: 0.58, sharpness: 0.80)
    }

    func playHullImpact() {
        playContinuous(intensity: 0.88, sharpness: 0.35, duration: 0.22)
    }

    func playExplosion(distanceMetres: Double) {
        let scale = Float(max(0.20, min(1.0, 260.0 / max(180.0, distanceMetres))))
        playContinuous(intensity: 0.92 * scale, sharpness: 0.25, duration: 0.34)
    }

    func playBoostIgnition() {
        playContinuous(intensity: 0.68, sharpness: 0.40, duration: 0.28)
    }

    func playDockingClamp() {
        playTransient(intensity: 0.82, sharpness: 0.30)
    }

    func playTransitBoom() {
        playContinuous(intensity: 0.95, sharpness: 0.18, duration: 0.42)
    }

    // MARK: - CoreHaptics Helpers

    private func playTransient(intensity: Float, sharpness: Float) {
        guard let engine else { return }
        let clampedI = max(0.05, min(1.0, intensity))
        let clampedS = max(0.05, min(1.0, sharpness))
        let event = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: clampedI),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: clampedS)
            ],
            relativeTime: 0
        )
        dispatch(events: [event], on: engine)
    }

    private func playContinuous(intensity: Float, sharpness: Float, duration: TimeInterval) {
        guard let engine else { return }
        let clampedI = max(0.05, min(1.0, intensity))
        let clampedS = max(0.05, min(1.0, sharpness))
        let event = CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: clampedI),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: clampedS)
            ],
            relativeTime: 0,
            duration: max(0.05, duration)
        )
        dispatch(events: [event], on: engine)
    }

    private func dispatch(events: [CHHapticEvent], on engine: CHHapticEngine) {
        guard let pattern = try? CHHapticPattern(events: events, parameters: []),
              let player = try? engine.makePlayer(with: pattern) else {
            return
        }
        try? engine.start()
        try? player.start(atTime: CHHapticTimeImmediate)
    }
}
