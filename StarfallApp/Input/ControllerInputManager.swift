import Foundation
import GameController
import Combine
import simd

struct ControllerButtonGlyphs: Sendable, Equatable {
    var confirm: String = "A"
    var cancel: String = "B"
    var target: String = "X"
    var map: String = "Y"
    var modifier: String = "LB"
    var camera: String = "RB"
    var primaryFire: String = "RT"
    var secondaryFire: String = "LT"
}

@MainActor
final class ControllerInputManager: ObservableObject {
    /// Non-published to avoid 60–120 Hz SwiftUI invalidation of `SpaceSceneView`.
    private(set) var state = InputStateComponent()
    @Published private(set) var controllerStatusText: String = "No Controller"
    @Published private(set) var isUsingVirtualController: Bool = false
    @Published private(set) var recentLogs: [String] = []
    @Published private(set) var glyphs = ControllerButtonGlyphs()
    @Published var deadZone: Float = 0.12
    @Published var responseExponent: Float = 2.10
    @Published var modernSteerMode: Bool = true
    @Published var touchLeftStick: SIMD2<Float> = .zero
    @Published var touchRightStick: SIMD2<Float> = .zero
    @Published var touchStrafeMode: Bool = false

    private(set) var activeController: GCController?
    private var connectObserver: NSObjectProtocol?
    private var disconnectObserver: NSObjectProtocol?

    // Previous-tick button states for edge detection & input logging
    private var prevLB = false
    private var prevRB = false
    private var prevA = false
    private var pendingBoostRequest = false
    var touchPrimaryFireHeld = false
    var touchSecondaryFireHeld = false
    private var prevB = false
    private var prevX = false
    private var prevY = false
    private var prevDpadUp = false
    private var prevDpadDown = false
    private var prevDpadLeft = false
    private var prevDpadRight = false
    private var prevMenu = false
    private var prevOptions = false
    private var prevPrimaryFire = false
    private var prevSecondaryFire = false

    init() {
        InputStateComponent.registerComponent()
        setupNotifications()
        refreshControllers()
    }

    private func setupNotifications() {
        connectObserver = NotificationCenter.default.addObserver(
            forName: .GCControllerDidConnect,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let name = (notification.object as? GCController)?.vendorName ?? "Controller"
            MainActor.assumeIsolated {
                self?.appendLog("Connected: \(name)")
                self?.refreshControllers()
            }
        }

        disconnectObserver = NotificationCenter.default.addObserver(
            forName: .GCControllerDidDisconnect,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let name = (notification.object as? GCController)?.vendorName ?? "Controller"
            MainActor.assumeIsolated {
                self?.appendLog("Disconnected: \(name)")
                self?.refreshControllers()
            }
        }

        GCController.startWirelessControllerDiscovery {}
    }

    private func refreshControllers() {
        let allControllers = GCController.controllers()
        let physicalControllers = allControllers.filter { $0.extendedGamepad != nil }

        if let physical = physicalControllers.first {
            activeController = physical
            ControllerHapticsManager.shared.attach(controller: physical)
            let vendor = physical.vendorName ?? "Game Controller"
            controllerStatusText = "\(vendor)"
            if let pad = physical.extendedGamepad {
                glyphs = ControllerButtonGlyphs(
                    confirm: pad.buttonA.localizedName ?? "A",
                    cancel: pad.buttonB.localizedName ?? "B",
                    target: pad.buttonX.localizedName ?? "X",
                    map: pad.buttonY.localizedName ?? "Y",
                    modifier: pad.leftShoulder.localizedName ?? "LB",
                    camera: pad.rightShoulder.localizedName ?? "RB",
                    primaryFire: pad.rightTrigger.localizedName ?? "RT",
                    secondaryFire: pad.leftTrigger.localizedName ?? "LT"
                )
            }
        } else {
            activeController = nil
            ControllerHapticsManager.shared.attach(controller: nil)
            glyphs = ControllerButtonGlyphs()
            controllerStatusText = isUsingVirtualController ? "Holo Touch Flight Sticks" : "Connect Pad (or tap Touch Pad)"
        }
    }

    func toggleVirtualController() {
        isUsingVirtualController.toggle()
        touchLeftStick = .zero
        touchRightStick = .zero
        if isUsingVirtualController {
            controllerStatusText = "Holo Touch Flight Sticks"
            appendLog("[HUD] Holo Touch Flight Sticks ON")
        } else {
            refreshControllers()
            appendLog("[HUD] Holo Touch Flight Sticks OFF")
        }
    }

    func setThrottle(_ value: Float) {
        state.throttle = min(1.0, max(-1.0, value))
        let pct = Int((state.throttle * 100.0).rounded())
        appendLog("[HUD] Throttle set to \(pct)%")
    }

    func toggleFlightAssist() {
        state.flightAssistEnabled.toggle()
        CockpitAudioManager.shared.playAvionicsToggle(enabled: state.flightAssistEnabled)
        appendLog("[HUD] Flight Assist: \(state.flightAssistEnabled ? "ON" : "OFF")")
    }

    func toggleAutoTrack() {
        state.autoTrackEnabled.toggle()
        CockpitAudioManager.shared.playAvionicsToggle(enabled: state.autoTrackEnabled)
        appendLog("[HUD] Target Auto-Track: \(state.autoTrackEnabled ? "ON" : "OFF")")
    }

    func deployHardpointsIfNeeded() {
        guard !state.hardpointsDeployed else { return }
        state.hardpointsDeployed = true
        CockpitAudioManager.shared.playAvionicsToggle(enabled: true)
        appendLog("[AUTO] Hardpoints DEPLOYED")
    }

    func clearTouchFiring() {
        touchPrimaryFireHeld = false
        touchSecondaryFireHeld = false
    }

    func requestBoost() {
        pendingBoostRequest = true
        appendLog("[HUD] Boost requested")
    }

    /// Polls the active controller on each simulation tick and updates `state`.
    func pollTick(deltaTime: TimeInterval) -> InputStateComponent {
        var next = state
        let dt = Float(min(max(deltaTime, 0.0), 0.1))
        next.boostTriggered = pendingBoostRequest
        pendingBoostRequest = false
        next.targetAheadTriggered = false
        next.nextSubsystemTriggered = false
        next.galaxyMapTriggered = false
        next.cycleWaypointTriggered = false
        next.quickDriveOrDockTriggered = false
        next.tractorScoopTriggered = false
        next.pipSYS = false
        next.pipENG = false
        next.pipWEP = false
        next.pipReset = false
        next.panelNavigation = nil
        next.pauseTriggered = false
        next.cameraToggleTriggered = false
        next.manualThrottleInput = 0.0

        guard let pad = activeController?.extendedGamepad else {
            let lVec = InputStateComponent.applyRadialStickCurve(touchLeftStick, deadZone: deadZone, exponent: responseExponent)
            let rVec = InputStateComponent.applyRadialStickCurve(touchRightStick, deadZone: deadZone, exponent: responseExponent)
            let lx = lVec.x; let ly = lVec.y
            let rx = rVec.x; let ry = rVec.y

            next.pitch = ly
            next.yaw = lx
            if touchStrafeMode {
                next.roll = lx * 0.28
                next.lateralThrust = rx
                next.verticalThrust = ry
            } else {
                next.roll = rx != 0.0 ? rx : (lx * 0.28)
                next.lateralThrust = 0.0
                next.verticalThrust = 0.0
                next.manualThrottleInput = ry
                if ry != 0.0 {
                    let updated = min(1.0, max(-1.0, next.throttle + ry * dt * 0.85))
                    next.throttle = (abs(updated) < 0.03 && abs(ry) < 0.35) ? 0.0 : updated
                }
            }
            next.lookYaw = 0.0
            next.lookPitch = 0.0
            next.primaryFireHeld = touchPrimaryFireHeld
            next.secondaryFireHeld = touchSecondaryFireHeld
            next.primaryFireValue = touchPrimaryFireHeld ? 1.0 : 0.0
            next.secondaryFireValue = touchSecondaryFireHeld ? 1.0 : 0.0
            state = next
            return next
        }
        let lbHeld = pad.leftShoulder.isPressed
        next.isModifierHeld = lbHeld

        if lbHeld != prevLB {
            let lbName = pad.leftShoulder.localizedName ?? "LB"
            appendLog(lbHeld ? "[\(lbName)] Modifier HELD" : "[\(lbName)] Modifier RELEASED")
            prevLB = lbHeld
        }

        let rbPressed = pad.rightShoulder.isPressed
        if rbPressed && !prevRB {
            let rbName = pad.rightShoulder.localizedName ?? "RB"
            next.cameraToggleTriggered = true
            appendLog("[\(rbName)] Toggle Camera View")
        }
        prevRB = rbPressed

        let rawL = SIMD2<Float>(
            min(1.0, max(-1.0, pad.leftThumbstick.xAxis.value + touchLeftStick.x)),
            min(1.0, max(-1.0, pad.leftThumbstick.yAxis.value + touchLeftStick.y))
        )
        let rawR = SIMD2<Float>(
            min(1.0, max(-1.0, pad.rightThumbstick.xAxis.value + touchRightStick.x)),
            min(1.0, max(-1.0, pad.rightThumbstick.yAxis.value + touchRightStick.y))
        )
        let lVec = InputStateComponent.applyRadialStickCurve(rawL, deadZone: deadZone, exponent: responseExponent)
        let rVec = InputStateComponent.applyRadialStickCurve(rawR, deadZone: deadZone, exponent: responseExponent)
        let lx = lVec.x; let ly = lVec.y
        let rx = rVec.x; let ry = rVec.y

        if lbHeld {
            next.pitch = 0.0
            next.roll = 0.0
            next.yaw = 0.0
            next.lateralThrust = lx
            next.verticalThrust = ly
            next.lookYaw = rx
            next.lookPitch = ry
        } else if modernSteerMode {
            next.pitch = ly
            next.yaw = lx
            next.roll = rx != 0.0 ? rx : (lx * 0.28)
            next.lateralThrust = 0.0
            next.verticalThrust = 0.0
            next.lookYaw = 0.0
            next.lookPitch = 0.0
            next.manualThrottleInput = ry

            if ry != 0.0 {
                let updated = min(1.0, max(-1.0, next.throttle + ry * dt * 0.85))
                next.throttle = (abs(updated) < 0.03 && abs(ry) < 0.35) ? 0.0 : updated
            }
        } else {
            next.pitch = ly
            next.roll = lx
            next.yaw = rx
            next.verticalThrust = ry
            next.lateralThrust = 0.0
            next.lookYaw = 0.0
            next.lookPitch = 0.0
        }

        // RT / LT: Primary/secondary fire (Default) vs Throttle up/down (Hold LB)
        let rtVal = pad.rightTrigger.value
        let ltVal = pad.leftTrigger.value

        if lbHeld {
            next.primaryFireValue = 0.0
            next.secondaryFireValue = 0.0
            next.primaryFireHeld = false
            next.secondaryFireHeld = false
            next.throttleDelta = rtVal - ltVal
            if abs(next.throttleDelta) > 0.05 {
                next.throttle = min(1.0, max(-1.0, next.throttle + next.throttleDelta * dt * 0.85))
            }
        } else {
            next.throttleDelta = 0.0
            next.primaryFireValue = max(rtVal, touchPrimaryFireHeld ? 1.0 : 0.0)
            next.secondaryFireValue = max(ltVal, touchSecondaryFireHeld ? 1.0 : 0.0)
            next.primaryFireHeld = rtVal > 0.25 || touchPrimaryFireHeld
            next.secondaryFireHeld = ltVal > 0.25 || touchSecondaryFireHeld

            if next.primaryFireHeld && !prevPrimaryFire {
                appendLog("[RT] Primary Pulse Lasers")
            }
            if next.secondaryFireHeld && !prevSecondaryFire {
                appendLog("[LT] Gimbal Multi-Cannons")
            }
            prevPrimaryFire = next.primaryFireHeld
            prevSecondaryFire = next.secondaryFireHeld
        }

        // Face buttons (A, B, X, Y)
        let aPressed = pad.buttonA.isPressed
        if aPressed && !prevA {
            let glyph = glyphs.confirm
            if lbHeld {
                next.hardpointsDeployed.toggle()
                CockpitAudioManager.shared.playAvionicsToggle(enabled: next.hardpointsDeployed)
                appendLog("[LB + \(glyph)] Hardpoints: \(next.hardpointsDeployed ? "DEPLOYED" : "RETRACTED")")
            } else {
                next.boostTriggered = true
                appendLog("[\(glyph)] Boost!")
            }
        }
        prevA = aPressed

        let bPressed = pad.buttonB.isPressed
        if bPressed && !prevB {
            let glyph = glyphs.cancel
            if lbHeld {
                next.landingGearDeployed.toggle()
                CockpitAudioManager.shared.playAvionicsToggle(enabled: next.landingGearDeployed)
                appendLog("[LB + \(glyph)] Landing Gear: \(next.landingGearDeployed ? "DOWN" : "UP")")
            } else {
                next.flightAssistEnabled.toggle()
                CockpitAudioManager.shared.playAvionicsToggle(enabled: next.flightAssistEnabled)
                appendLog("[\(glyph)] Flight Assist: \(next.flightAssistEnabled ? "ON" : "OFF")")
            }
        }
        prevB = bPressed

        let xPressed = pad.buttonX.isPressed
        if xPressed && !prevX {
            let glyph = glyphs.target
            if lbHeld {
                next.nextSubsystemTriggered = true
                appendLog("[LB + \(glyph)] Next Subsystem")
            } else {
                next.targetAheadTriggered = true
                appendLog("[\(glyph)] Target Lock")
            }
        }
        prevX = xPressed

        let yPressed = pad.buttonY.isPressed
        if yPressed && !prevY {
            let glyph = glyphs.map
            if lbHeld {
                next.cargoScoopDeployed.toggle()
                CockpitAudioManager.shared.playAvionicsToggle(enabled: next.cargoScoopDeployed)
                appendLog("[LB + \(glyph)] Cargo Scoop: \(next.cargoScoopDeployed ? "OPEN" : "CLOSED")")
            } else {
                next.galaxyMapTriggered = true
                appendLog("[\(glyph)] Nav Map")
            }
        }
        prevY = yPressed

        // D-pad: Power pips (Default) vs Flight Nav / Drive / Scoop actions (Hold LB)
        let dUp = pad.dpad.up.isPressed
        if dUp && !prevDpadUp {
            if lbHeld {
                next.panelNavigation = .up
                next.quickDriveOrDockTriggered = true
                appendLog("[LB + D-Up] Engage Cruise / Dock")
            } else {
                next.pipENG = true
                appendLog("[D-Up] +1 Pip ENG")
            }
        }
        prevDpadUp = dUp

        let dDown = pad.dpad.down.isPressed
        if dDown && !prevDpadDown {
            if lbHeld {
                next.panelNavigation = .down
                next.tractorScoopTriggered = true
                appendLog("[LB + D-Down] Tractor Scoop")
            } else {
                next.pipReset = true
                appendLog("[D-Down] Reset Pips (2/2/2)")
            }
        }
        prevDpadDown = dDown

        let dLeft = pad.dpad.left.isPressed
        if dLeft && !prevDpadLeft {
            if lbHeld {
                next.panelNavigation = .left
                next.cycleWaypointTriggered = true
                appendLog("[LB + D-Left] Next Waypoint")
            } else {
                next.pipSYS = true
                appendLog("[D-Left] +1 Pip SYS")
            }
        }
        prevDpadLeft = dLeft

        let dRight = pad.dpad.right.isPressed
        if dRight && !prevDpadRight {
            if lbHeld {
                next.panelNavigation = .right
                next.cycleWaypointTriggered = true
                appendLog("[LB + D-Right] Next Waypoint")
            } else {
                next.pipWEP = true
                appendLog("[D-Right] +1 Pip WEP")
            }
        }
        prevDpadRight = dRight

        let menuPressed = pad.buttonMenu.isPressed
        if menuPressed && !prevMenu {
            next.pauseTriggered = true
        }
        prevMenu = menuPressed

        let optionsPressed = pad.buttonOptions?.isPressed ?? false
        if optionsPressed && !prevOptions {
            next.autoTrackEnabled.toggle()
            CockpitAudioManager.shared.playAvionicsToggle(enabled: next.autoTrackEnabled)
            appendLog("[Options] Auto-Track: \(next.autoTrackEnabled ? "ON" : "OFF")")
        }
        prevOptions = optionsPressed

        state = next
        return next
    }

    private func appendLog(_ entry: String) {
        print("[StarfallInput] \(entry)")
        recentLogs.insert(entry, at: 0)
        if recentLogs.count > 6 {
            recentLogs.removeLast(recentLogs.count - 6)
        }
    }
}
