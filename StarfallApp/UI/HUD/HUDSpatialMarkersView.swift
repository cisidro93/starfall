import SwiftUI

struct CenterSpatialHUDOverlay: View {
    let hud: FlightHUDTelemetry

    var body: some View {
        ZStack {
            if hud.showShieldHitFlash {
                Rectangle()
                    .strokeBorder(
                        hud.playerShields > 0 ? StarfallTheme.Colors.accentSteel : StarfallTheme.Colors.statusAlert,
                        lineWidth: 6
                    )
                    .opacity(0.65)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            if hud.isHyperspaceJumping {
                transitTunnelOverlay
            } else {
                spatialMarkersLayer
            }
        }
        .allowsHitTesting(false)
    }

    private var spatialMarkersLayer: some View {
        ZStack {
            boresightReticle

            if hud.showHitMarker {
                hitMarkerCross
            }

            if hud.hasValidPrograde {
                progradePip
                    .offset(x: hud.progradeOffsetX, y: hud.progradeOffsetY)
            }

            if hud.waypointIsOnScreen {
                waypointMarker
                    .offset(x: hud.waypointScreenX, y: hud.waypointScreenY)
            }

            if hud.hasLockedAsteroid && hud.lockedAsteroidIsOnScreen {
                asteroidMarker
                    .offset(x: hud.lockedAsteroidScreenX, y: hud.lockedAsteroidScreenY)
            }

            if hud.hasLockedTarget && hud.targetIsOnScreen {
                targetBracketMarker
                    .offset(x: hud.targetScreenX, y: hud.targetScreenY)

                leadReticlePip
                    .offset(x: hud.leadScreenX, y: hud.leadScreenY)
            }

            if hud.isFSDCharging {
                driveChargingBanner
            }
        }
    }

    private var boresightReticle: some View {
        ZStack {
            Circle()
                .strokeBorder(StarfallTheme.Colors.hairlineStrong, lineWidth: StarfallTheme.Border.standard)
                .frame(width: 44, height: 44)
            Circle()
                .fill(hud.isInBlueZone ? StarfallTheme.Colors.statusNominal : StarfallTheme.Colors.inkPrimary)
                .frame(width: 4, height: 4)
            HStack(spacing: 34) {
                Rectangle().fill(StarfallTheme.Colors.accentSteel).frame(width: 10, height: 1)
                Rectangle().fill(StarfallTheme.Colors.accentSteel).frame(width: 10, height: 1)
            }
        }
    }

    private var hitMarkerCross: some View {
        let color = hud.lastHitWasShield ? StarfallTheme.Colors.accentSteel : StarfallTheme.Colors.statusAlert
        return ZStack {
            Rectangle().fill(color).frame(width: 18, height: 2).rotationEffect(.degrees(45))
            Rectangle().fill(color).frame(width: 18, height: 2).rotationEffect(.degrees(-45))
        }
    }

    private var progradePip: some View {
        Circle()
            .strokeBorder(StarfallTheme.Colors.inkSecondary, lineWidth: StarfallTheme.Border.standard)
            .frame(width: 12, height: 12)
    }

    /// Anchor diamond directly at exact projected `(x, y)`; label hangs cleanly below via overlay.
    private var waypointMarker: some View {
        let tone = hud.waypointKind.tone
        return Rectangle()
            .strokeBorder(tone.inkColor, lineWidth: StarfallTheme.Border.emphasis)
            .frame(width: 16, height: 16)
            .rotationEffect(.degrees(45))
            .overlay(alignment: .top) {
                Text("\(hud.waypointName.uppercased()) \(hud.waypointDistanceText)")
                    .font(StarfallTheme.Typography.label)
                    .foregroundStyle(tone.inkColor)
                    .fixedSize()
                    .offset(y: 22)
            }
    }

    private var asteroidMarker: some View {
        Rectangle()
            .strokeBorder(StarfallTheme.Colors.statusCaution, lineWidth: StarfallTheme.Border.emphasis)
            .frame(width: 30, height: 30)
            .overlay(alignment: .top) {
                VStack(spacing: 2) {
                    Text("\(hud.lockedAsteroidName) \(Int(hud.lockedAsteroidIntegrity))%")
                        .font(StarfallTheme.Typography.label)
                        .foregroundStyle(StarfallTheme.Colors.statusCaution)
                        .fixedSize()
                    Text(hud.lockedAsteroidDistanceText)
                        .font(StarfallTheme.Typography.label)
                        .foregroundStyle(StarfallTheme.Colors.inkSecondary)
                        .fixedSize()
                }
                .offset(y: 34)
            }
    }

    /// Anchor target bracket centered precisely on 3D entity `(x, y)` (zero VStack upward shift!).
    private var targetBracketMarker: some View {
        ZStack {
            TacticalCornerTicksShape(tickLength: 8)
                .stroke(StarfallTheme.Colors.statusAlert, lineWidth: StarfallTheme.Border.emphasis)
                .frame(width: 36, height: 36)
        }
        .overlay(alignment: .top) {
            VStack(spacing: 1) {
                Text("\(hud.targetName) \(hud.targetDistanceText)")
                    .font(StarfallTheme.Typography.label)
                    .foregroundStyle(StarfallTheme.Colors.statusAlert)
                    .fixedSize()
                if !hud.targetStateText.isEmpty {
                    Text(hud.targetStateText)
                        .font(StarfallTheme.Typography.label)
                        .foregroundStyle(StarfallTheme.Colors.inkSecondary)
                        .fixedSize()
                }
            }
            .offset(y: 40)
        }
    }

    private var leadReticlePip: some View {
        Circle()
            .strokeBorder(StarfallTheme.Colors.statusCaution, lineWidth: StarfallTheme.Border.emphasis)
            .frame(width: 12, height: 12)
    }

    private var driveChargingBanner: some View {
        VStack {
            Spacer().frame(height: 112)
            StarfallPanelFrame(tone: .caution, isHUD: true, isChamfered: true, showCornerTicks: true) {
                Text(hud.fsdCountdownText.uppercased())
                    .font(StarfallTheme.Typography.stencilHeader)
                    .foregroundStyle(StarfallTheme.Colors.statusCaution)
            }
            Spacer()
        }
    }

    private var transitTunnelOverlay: some View {
        ZStack {
            StarfallTheme.Colors.canvasVoid.opacity(0.72).ignoresSafeArea()
            StarfallPanelFrame(title: "PHASE TRANSIT", tone: .steel, isChamfered: true, showCornerTicks: true) {
                VStack(spacing: StarfallTheme.Spacing.xs) {
                    Text("CORRIDOR ACTIVE → \(hud.hyperspaceDestinationName.uppercased())")
                        .font(StarfallTheme.Typography.sectionTitle)
                        .foregroundStyle(StarfallTheme.Colors.inkPrimary)
                    Text("TELEMETRY SYNCHRONIZING")
                        .font(StarfallTheme.Typography.label)
                        .foregroundStyle(StarfallTheme.Colors.accentSteel)
                }
            }
        }
    }
}
