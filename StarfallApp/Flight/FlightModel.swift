import Foundation
import RealityKit
import simd

/// Data-driven ship tuning specification decoded from JSON.
struct ShipSpec: Codable, Sendable, Equatable {
    var id: String
    var name: String
    var shipClass: String
    var maxSpeed: Float
    var reverseMaxSpeed: Float
    var boostSpeed: Float
    var forwardAcceleration: Float
    var reverseAcceleration: Float
    var lateralAcceleration: Float
    var verticalAcceleration: Float
    var pitchRateDeg: Float
    var rollRateDeg: Float
    var yawRateDeg: Float
    var angularResponse: Float
    var linearDampingFA: Float
    var boostDuration: Float
    var boostCooldown: Float
    var boostAcceleration: Float

    static let starterKestrelJSON = """
    {
      "id": "sf1v_kestrel",
      "name": "SF-1V Kestrel",
      "shipClass": "Light Interceptor",
      "maxSpeed": 260.0,
      "reverseMaxSpeed": 130.0,
      "boostSpeed": 440.0,
      "forwardAcceleration": 95.0,
      "reverseAcceleration": 65.0,
      "lateralAcceleration": 68.0,
      "verticalAcceleration": 68.0,
      "pitchRateDeg": 62.0,
      "rollRateDeg": 95.0,
      "yawRateDeg": 58.0,
      "angularResponse": 11.0,
      "linearDampingFA": 5.5,
      "boostDuration": 2.2,
      "boostCooldown": 4.5,
      "boostAcceleration": 220.0
    }
    """

    static func loadStarterSpec() -> ShipSpec {
        let data = Data(starterKestrelJSON.utf8)
        if let decoded = try? JSONDecoder().decode(ShipSpec.self, from: data) {
            return decoded
        }
        return ShipSpec(
            id: "sf1v_kestrel",
            name: "SF-1V Kestrel",
            shipClass: "Light Interceptor",
            maxSpeed: 260.0,
            reverseMaxSpeed: 130.0,
            boostSpeed: 440.0,
            forwardAcceleration: 95.0,
            reverseAcceleration: 65.0,
            lateralAcceleration: 68.0,
            verticalAcceleration: 68.0,
            pitchRateDeg: 62.0,
            rollRateDeg: 95.0,
            yawRateDeg: 58.0,
            angularResponse: 11.0,
            linearDampingFA: 5.5,
            boostDuration: 2.2,
            boostCooldown: 4.5,
            boostAcceleration: 220.0
        )
    }
}

enum ShipCameraMode: String, Sendable {
    case cockpit = "COCKPIT"
    case chase = "CHASE"
}

/// RealityKit component storing the player's 6DOF Newtonian flight state.
struct FlightComponent: Component, Sendable {
    var spec: ShipSpec
    /// Linear velocity in world space (m/s).
    var velocity: SIMD3<Float> = .zero
    /// Local-space angular velocity (rad/s) around (pitch X, yaw Y, roll Z).
    var angularVelocity: SIMD3<Float> = .zero
    /// Current ship orientation in world space.
    var orientation: simd_quatf = simd_quatf(angle: 0, axis: SIMD3<Float>(0, 1, 0))
    /// Remaining active boost burn time (s).
    var boostTimeRemaining: Float = 0.0
    /// Remaining boost capacitor cooldown time (s).
    var boostCooldownRemaining: Float = 0.0
    /// Local-frame G-force felt by the pilot (for cockpit camera & HUD feedback).
    var localGForce: SIMD3<Float> = .zero

    init(spec: ShipSpec = ShipSpec.loadStarterSpec()) {
        self.spec = spec
    }

    var speed: Float {
        simd_length(velocity)
    }

    var isBoosting: Bool {
        boostTimeRemaining > 0.0
    }

    var canBoost: Bool {
        boostCooldownRemaining <= 0.0 && boostTimeRemaining <= 0.0
    }

    /// 0...1 readiness of the boost capacitor.
    var boostChargeFraction: Float {
        guard spec.boostCooldown > 0 else { return 1.0 }
        return min(1.0, max(0.0, 1.0 - boostCooldownRemaining / spec.boostCooldown))
    }

    var forwardVector: SIMD3<Float> {
        orientation.act(SIMD3<Float>(0, 0, -1))
    }

    var rightVector: SIMD3<Float> {
        orientation.act(SIMD3<Float>(1, 0, 0))
    }

    var upVector: SIMD3<Float> {
        orientation.act(SIMD3<Float>(0, 1, 0))
    }
}

enum FlightPhysics {
    static let fixedTimeStep: Double = 1.0 / 60.0

    /// Advances the ship's 6DOF Newtonian physics by one fixed 60 Hz step.
    /// Returns `true` if a boost burn ignited during this tick.
    @discardableResult
    static func stepFixedTick(
        flight: inout FlightComponent,
        input: InputStateComponent,
        worldPosition: inout WorldPositionComponent,
        dt: Float,
        engineSpeedMultiplier: Float = 1.0,
        boostRechargeMultiplier: Float = 1.0,
        targetAssistLocalDir: SIMD3<Float>? = nil
    ) -> Bool {
        let spec = flight.spec
        let previousVelocity = flight.velocity
        let gearCapMultiplier: Float = input.landingGearDeployed ? 0.50 : 1.0
        let scaledMaxSpeed = spec.maxSpeed * engineSpeedMultiplier * gearCapMultiplier
        let scaledReverseMax = spec.reverseMaxSpeed * engineSpeedMultiplier * gearCapMultiplier
        let scaledBoostSpeed = spec.boostSpeed * engineSpeedMultiplier
        let turnMultiplier = 1.0 + max(0.0, engineSpeedMultiplier - 1.0) * 0.55

        // 1. Boost timers (cooldown only starts after active burn finishes so HUD stays accurate)
        var didIgniteBoost = false
        if flight.boostTimeRemaining > 0.0 {
            flight.boostTimeRemaining = max(0.0, flight.boostTimeRemaining - dt)
        } else if flight.boostCooldownRemaining > 0.0 {
            flight.boostCooldownRemaining = max(0.0, flight.boostCooldownRemaining - dt * boostRechargeMultiplier)
        }
        if input.boostTriggered && flight.canBoost && !input.landingGearDeployed {
            flight.boostTimeRemaining = spec.boostDuration
            flight.boostCooldownRemaining = spec.boostCooldown
            didIgniteBoost = true
        }

        // 2. Rotational 6DOF physics + Blue Zone agility driven by actual forward speed fraction
        let forwardSpeed = simd_dot(flight.velocity, flight.forwardVector)
        let speedFraction = abs(forwardSpeed) / max(1.0, spec.maxSpeed * engineSpeedMultiplier)
        let distFromBlueCenter = abs(speedFraction - 0.50)
        let blueZoneBonus = max(0.0, 1.0 - distFromBlueCenter / 0.25)
        let blueZoneAgility: Float = 0.85 + 0.50 * blueZoneBonus

        let maxPitchRad = (spec.pitchRateDeg * blueZoneAgility * turnMultiplier) * .pi / 180.0
        let maxRollRad = (spec.rollRateDeg * turnMultiplier) * .pi / 180.0
        let maxYawRad = (spec.yawRateDeg * blueZoneAgility * turnMultiplier) * .pi / 180.0

        var aimDamping: Float = 1.0
        var assistPitchRad: Float = 0.0
        var assistYawRad: Float = 0.0

        if let tDir = targetAssistLocalDir {
            let forwardAlignment = -tDir.z
            if forwardAlignment > 0.85 {
                let proximity = min(1.0, (forwardAlignment - 0.85) / 0.15)
                aimDamping = 1.0 - 0.42 * proximity
            }
            // Only inject proportional auto-track when Flight Assist is ON (avoids FA-OFF oscillation)
            if input.autoTrackEnabled && input.flightAssistEnabled {
                let yawErr = tDir.x
                let pitchErr = tDir.y
                let trackGain: Float = (input.primaryFireHeld || input.secondaryFireHeld) ? 2.1 : 1.35
                assistPitchRad = min(max(pitchErr * trackGain, -maxPitchRad * 0.72), maxPitchRad * 0.72)
                assistYawRad = min(max(-yawErr * trackGain, -maxYawRad * 0.72), maxYawRad * 0.72)
            }
        }

        // Gentle horizon self-leveling only when pilot is flying straight & level with FA ON
        var autoLevelRollRad: Float = 0.0
        if input.flightAssistEnabled && abs(input.roll) < 0.05 && abs(input.pitch) < 0.15 && abs(input.yaw) < 0.15 {
            let localWorldUp = flight.orientation.inverse.act(SIMD3<Float>(0, 1, 0))
            if localWorldUp.y > 0.25 {
                autoLevelRollRad = min(max(-localWorldUp.x * 0.85, -maxRollRad * 0.24), maxRollRad * 0.24)
            }
        }

        let targetAngular = SIMD3<Float>(
            input.pitch * maxPitchRad * aimDamping + assistPitchRad,
            -input.yaw * maxYawRad * aimDamping + assistYawRad,
            -input.roll * maxRollRad + autoLevelRollRad
        )

        if input.flightAssistEnabled {
            let blend = min(1.0, spec.angularResponse * dt)
            flight.angularVelocity += (targetAngular - flight.angularVelocity) * blend
        } else {
            let torqueScale: Float = 2.4
            flight.angularVelocity += targetAngular * torqueScale * dt
            flight.angularVelocity.x = min(max(flight.angularVelocity.x, -maxPitchRad * 1.25), maxPitchRad * 1.25)
            flight.angularVelocity.y = min(max(flight.angularVelocity.y, -maxYawRad * 1.25), maxYawRad * 1.25)
            flight.angularVelocity.z = min(max(flight.angularVelocity.z, -maxRollRad * 1.25), maxRollRad * 1.25)
        }

        let angSpeed = simd_length(flight.angularVelocity)
        if angSpeed > 0.00001 {
            let axis = flight.angularVelocity / angSpeed
            let deltaRot = simd_quatf(angle: angSpeed * dt, axis: axis)
            flight.orientation = simd_normalize(simd_mul(flight.orientation, deltaRot))
        }

        // 3. Linear 6DOF physics (supports reverse throttle [-1, 1] and momentary FA-OFF thrust)
        let forward = flight.forwardVector
        let right = flight.rightVector
        let up = flight.upVector

        let maxAllowedSpeed = input.throttle < 0.0 && !flight.isBoosting ? scaledReverseMax : scaledMaxSpeed
        let effectiveMaxSpeed: Float = flight.isBoosting
            ? scaledBoostSpeed
            : (flight.speed > maxAllowedSpeed ? max(maxAllowedSpeed, flight.speed - 75.0 * dt) : maxAllowedSpeed)

        if input.flightAssistEnabled {
            let clampedThrottle = max(-1.0, min(1.0, input.throttle))
            let forwardCommandSpeed: Float
            if flight.isBoosting {
                forwardCommandSpeed = scaledBoostSpeed
            } else if clampedThrottle >= 0.0 {
                forwardCommandSpeed = clampedThrottle * scaledMaxSpeed
            } else {
                forwardCommandSpeed = clampedThrottle * scaledReverseMax
            }
            let lateralCommandSpeed = input.lateralThrust * (scaledMaxSpeed * 0.65)
            let verticalCommandSpeed = input.verticalThrust * (scaledMaxSpeed * 0.65)

            let desiredVelocity = forward * forwardCommandSpeed
                + right * lateralCommandSpeed
                + up * verticalCommandSpeed

            let velocityError = desiredVelocity - flight.velocity
            let forwardAccel = flight.isBoosting ? spec.boostAcceleration : spec.forwardAcceleration

            let errFwd = simd_dot(velocityError, forward)
            let errRight = simd_dot(velocityError, right)
            let errUp = simd_dot(velocityError, up)

            let maxDeltaFwd = (errFwd >= 0 ? forwardAccel : spec.reverseAcceleration) * dt
            let maxDeltaRight = spec.lateralAcceleration * dt
            let maxDeltaUp = spec.verticalAcceleration * dt

            let stepFwd = min(max(errFwd * spec.linearDampingFA * dt, -maxDeltaFwd), maxDeltaFwd)
            let stepRight = min(max(errRight * spec.linearDampingFA * dt, -maxDeltaRight), maxDeltaRight)
            let stepUp = min(max(errUp * spec.linearDampingFA * dt, -maxDeltaUp), maxDeltaUp)

            flight.velocity += forward * stepFwd + right * stepRight + up * stepUp
        } else {
            let momentaryCmd = max(-1.0, min(1.0, input.manualThrottleInput + input.throttleDelta))
            let fwdThrust: Float
            if flight.isBoosting {
                fwdThrust = spec.boostAcceleration
            } else if momentaryCmd >= 0.0 {
                fwdThrust = momentaryCmd * spec.forwardAcceleration
            } else {
                fwdThrust = momentaryCmd * spec.reverseAcceleration
            }
            let accelWorld = forward * fwdThrust
                + right * (input.lateralThrust * spec.lateralAcceleration)
                + up * (input.verticalThrust * spec.verticalAcceleration)

            flight.velocity += accelWorld * dt
        }

        let currentSpeed = simd_length(flight.velocity)
        if currentSpeed > effectiveMaxSpeed && currentSpeed > 0.001 {
            flight.velocity = (flight.velocity / currentSpeed) * effectiveMaxSpeed
        }

        // 4. Compute pilot local G-force
        let worldAccel = (flight.velocity - previousVelocity) / max(dt, 0.001)
        let invRot = flight.orientation.inverse
        let rawG = invRot.act(worldAccel) / 9.81
        flight.localGForce = flight.localGForce * 0.82 + rawG * 0.18

        // 5. Integrate double-precision world position
        worldPosition.position += SIMD3<Double>(
            Double(flight.velocity.x) * Double(dt),
            Double(flight.velocity.y) * Double(dt),
            Double(flight.velocity.z) * Double(dt)
        )
        return didIgniteBoost
    }
}
