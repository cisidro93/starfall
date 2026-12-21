import SwiftUI

@MainActor
struct FlightHUDTelemetry {
    var shipName: String = "SF-1V Kestrel"
    var currentSystemName: String = "Sol"
    var currentSystemSecurity: String = "1.0 HIGH-SEC"
    var credits: Int = 25_000
    var unclaimedBountiesCR: Int = 0
    var cargoSummaryText: String = "0/20 T"
    var fuelTons: Float = 16.0
    var maxFuelTons: Float = 16.0
    var statusBannerText: String = "SYSTEMS ONLINE"
    var radioSender: String = "FLIGHT CONTROL"
    var radioMessage: String = "Maintain safe speed inside the station perimeter."
    var autopilotStatusText: String = ""
    var contextualPromptText: String = ""
    var isAudioMuted: Bool = false

    var speedMetresPerSec: Float = 0.0
    var maxSpeed: Float = 260.0
    var boostSpeed: Float = 440.0
    var throttle: Float = 0.35
    var blueZoneMinFrac: Float = 0.21
    var blueZoneMaxFrac: Float = 0.38
    var isInBlueZone: Bool = false
    var isBoosting: Bool = false
    var boostChargeFraction: Float = 1.0
    var flightAssistEnabled: Bool = true
    var autoTrackEnabled: Bool = true
    var hardpointsDeployed: Bool = false
    var landingGearDeployed: Bool = false
    var cargoScoopDeployed: Bool = false
    var cameraMode: ShipCameraMode = .cockpit

    // Tachyon Drive & Docking state
    var isFSDCharging: Bool = false
    var fsdCountdownText: String = ""
    var isHyperspaceJumping: Bool = false
    var hyperspaceDestinationName: String = ""
    var canDockAtStation: Bool = false

    // Prograde drift indicator
    var progradeOffsetX: CGFloat = 0.0
    var progradeOffsetY: CGFloat = 0.0
    var hasValidPrograde: Bool = false

    // Active Waypoint projection & Compass Nav-Ball
    var waypointName: String = "Gagarin Gateway"
    var waypointKind: WaypointKind = .station
    var waypointDistanceText: String = "900 m"
    var waypointETAText: String = "0:04"
    var waypointSupportsLocalJump: Bool = true
    var waypointIsInterstellar: Bool = false
    var waypointScreenX: CGFloat = 0.0
    var waypointScreenY: CGFloat = 0.0
    var waypointIsOnScreen: Bool = true
    var waypointBearingAngle: Double = 0.0
    var waypointIsInFront: Bool = true
    var compassDotX: CGFloat = 0.0
    var compassDotY: CGFloat = 0.0
    var isMassLocked: Bool = false

    // 3D Holographic Sensor Disc & Tactical Overview contacts
    var sensorContacts: [SensorDiscContact] = []
    var overviewContacts: [OverviewContactItem] = []

    // Combat Target Lock & Predictive Lead Reticle
    var hasLockedTarget: Bool = false
    var targetName: String = "NO TARGET"
    var targetStateText: String = ""
    var targetSubsystem: String = "CHASSIS / HULL"
    var targetDistanceText: String = "--"
    var targetShields: Float = 100.0
    var targetHull: Float = 100.0
    var targetScreenX: CGFloat = 0.0
    var targetScreenY: CGFloat = 0.0
    var targetIsOnScreen: Bool = false
    var targetBearingAngle: Double = 0.0
    var leadScreenX: CGFloat = 0.0
    var leadScreenY: CGFloat = 0.0
    var showHitMarker: Bool = false
    var lastHitWasShield: Bool = true
    var showShieldHitFlash: Bool = false
    var totalKills: Int = 0

    // Locked Asteroid Mining Marker
    var hasLockedAsteroid: Bool = false
    var lockedAsteroidName: String = ""
    var lockedAsteroidIntegrity: Float = 100.0
    var lockedAsteroidDistanceText: String = "--"
    var lockedAsteroidScreenX: CGFloat = 0.0
    var lockedAsteroidScreenY: CGFloat = 0.0
    var lockedAsteroidIsOnScreen: Bool = false

    // Player Shields, Hull, Weapon Capacitor, Heat & Multi-Cannon Ammo
    var playerShields: Float = 100.0
    var playerHull: Float = 100.0
    var weaponCapacitor: Float = 100.0
    var weaponHeat: Float = 0.0
    var isWeaponOverheated: Bool = false
    var cannonAmmo: Int = 60
    var cannonMaxAmmo: Int = 60
    var cannonReloading: Bool = false
    var sysPips: Int = 2
    var engPips: Int = 2
    var wepPips: Int = 2

    // Orbital distances
    var stationDistanceMetres: Double = 900.0
    var earthAltitudeKm: Double = 9_100.0
    var moonDistanceKm: Double = 384_400.0
    var originRecenterCount: Int = 0
}
