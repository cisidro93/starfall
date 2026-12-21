import SwiftUI

struct FlightTuningDrawerView: View {
    @Binding var spec: ShipSpec
    @Binding var deadZone: Float
    @Binding var responseExponent: Float
    @Binding var modernSteerMode: Bool
    @Binding var minimalHUDMode: Bool
    @ObservedObject var debugMetrics: DebugMetrics
    @ObservedObject var audioManager: CockpitAudioManager = .shared
    let onResetDefaults: () -> Void
    let onClose: () -> Void

    @State private var selectedSection: Int = 0 // 0 = Flight, 1 = Audio

    var body: some View {
        StarfallPanelFrame(
            title: "CFG // FLIGHT & AUDIO CONSOLE",
            subtitle: spec.name.uppercased(),
            tone: .steel,
            isHUD: false,
            isChamfered: true,
            showCornerTicks: true
        ) {
            VStack(alignment: .leading, spacing: StarfallTheme.Spacing.sm) {
                topActionStrip
                sectionTabs
                ScrollView {
                    if selectedSection == 0 {
                        flightTuningBody
                    } else {
                        audioMixBody
                    }
                }
            }
            .frame(width: 472, height: 476)
        }
    }

    private var topActionStrip: some View {
        HStack(spacing: StarfallTheme.Spacing.sm) {
            StarfallStatusPip(label: "LIVE 60 HZ", tone: .nominal, isActive: true, isFilled: true)
            Spacer(minLength: 0)
            StarfallTerminalButton(
                title: "RESET",
                tone: .neutral,
                action: {
                    CockpitAudioManager.shared.playUIConfirm()
                    onResetDefaults()
                }
            )
            StarfallTerminalButton(
                title: "DONE",
                tone: .caution,
                action: {
                    CockpitAudioManager.shared.playUICancel()
                    onClose()
                }
            )
        }
    }

    private var sectionTabs: some View {
        HStack(spacing: StarfallTheme.Spacing.xs) {
            StarfallTerminalButton(
                title: "FLIGHT & INPUT",
                tone: selectedSection == 0 ? .steel : .neutral,
                isSelected: selectedSection == 0,
                fillsWidth: true,
                action: {
                    selectedSection = 0
                    CockpitAudioManager.shared.playUINavTick()
                }
            )
            StarfallTerminalButton(
                title: "AUDIO MIX",
                tone: selectedSection == 1 ? .steel : .neutral,
                isSelected: selectedSection == 1,
                fillsWidth: true,
                action: {
                    selectedSection = 1
                    CockpitAudioManager.shared.playUINavTick()
                }
            )
        }
    }

    private var flightTuningBody: some View {
        VStack(alignment: .leading, spacing: StarfallTheme.Spacing.sm) {
            Toggle(isOn: $modernSteerMode) {
                Text("MODERN STICK AIM (L-NOSE / R-THROTTLE+ROLL)")
                    .font(StarfallTheme.Typography.label)
                    .foregroundStyle(StarfallTheme.Colors.statusNominal)
            }
            .tint(StarfallTheme.Colors.statusNominal)

            Toggle(isOn: $minimalHUDMode) {
                Text("MINIMAL CINEMATIC HUD")
                    .font(StarfallTheme.Typography.label)
                    .foregroundStyle(StarfallTheme.Colors.accentSteel)
            }
            .tint(StarfallTheme.Colors.accentSteel)

            Toggle(isOn: $debugMetrics.isVisible) {
                Text("SHOW DEBUG TELEMETRY OVERLAY")
                    .font(StarfallTheme.Typography.label)
                    .foregroundStyle(StarfallTheme.Colors.inkPrimary)
            }
            .tint(StarfallTheme.Colors.statusCaution)

            Rectangle().fill(StarfallTheme.Colors.hairline).frame(height: StarfallTheme.Border.thin)

            TuningSliderRow(label: "MAX CRUISE SPEED", value: $spec.maxSpeed, range: 140...450, unit: "m/s", format: "%.0f")
            TuningSliderRow(label: "BOOST IMPULSE SPEED", value: $spec.boostSpeed, range: 280...750, unit: "m/s", format: "%.0f")
            TuningSliderRow(label: "FORWARD ACCEL", value: $spec.forwardAcceleration, range: 30...160, unit: "m/s²", format: "%.0f")
            TuningSliderRow(label: "LATERAL / VERT STRAFE", value: $spec.lateralAcceleration, range: 20...120, unit: "m/s²", format: "%.0f")
            TuningSliderRow(label: "PITCH RATE", value: $spec.pitchRateDeg, range: 35...130, unit: "°/s", format: "%.0f")
            TuningSliderRow(label: "ROLL RATE", value: $spec.rollRateDeg, range: 60...240, unit: "°/s", format: "%.0f")
            TuningSliderRow(label: "YAW RATE", value: $spec.yawRateDeg, range: 20...95, unit: "°/s", format: "%.0f")
            TuningSliderRow(label: "FA DAMPING", value: $spec.linearDampingFA, range: 0.8...8.0, unit: "1/s", format: "%.2f")
            TuningSliderRow(label: "STICK DEAD-ZONE", value: $deadZone, range: 0.02...0.28, unit: "", format: "%.2f")
            TuningSliderRow(label: "STICK CURVE", value: $responseExponent, range: 1.0...2.8, unit: "exp", format: "%.2f")
        }
        .padding(.trailing, StarfallTheme.Spacing.xxs)
    }

    private var audioMixBody: some View {
        VStack(alignment: .leading, spacing: StarfallTheme.Spacing.sm) {
            Toggle(isOn: $audioManager.mixSettings.covasEnabled) {
                Text("DRY NAVAL COVAS & COMMS CUES")
                    .font(StarfallTheme.Typography.label)
                    .foregroundStyle(StarfallTheme.Colors.statusNominal)
            }
            .tint(StarfallTheme.Colors.statusNominal)

            Toggle(isOn: $audioManager.mixSettings.isMuted) {
                Text("MUTE ALL AUDIO")
                    .font(StarfallTheme.Typography.label)
                    .foregroundStyle(StarfallTheme.Colors.statusCaution)
            }
            .tint(StarfallTheme.Colors.statusCaution)

            Rectangle().fill(StarfallTheme.Colors.hairline).frame(height: StarfallTheme.Border.thin)

            TuningSliderRow(label: "MASTER BUS", value: $audioManager.mixSettings.masterVolume, range: 0...1, unit: "%", format: "%.0f", displayScale: 100)
            TuningSliderRow(label: "SFX (WEAPONS / HULL)", value: $audioManager.mixSettings.sfxVolume, range: 0...1, unit: "%", format: "%.0f", displayScale: 100)
            TuningSliderRow(label: "AMBIENCE (DRIVE / BAY)", value: $audioManager.mixSettings.ambienceVolume, range: 0...1, unit: "%", format: "%.0f", displayScale: 100)
            TuningSliderRow(label: "ADAPTIVE UNDERSCORE", value: $audioManager.mixSettings.musicVolume, range: 0...1, unit: "%", format: "%.0f", displayScale: 100)
            TuningSliderRow(label: "UI & AVIONICS", value: $audioManager.mixSettings.uiVolume, range: 0...1, unit: "%", format: "%.0f", displayScale: 100)
            TuningSliderRow(label: "RADIO / COMMS", value: $audioManager.mixSettings.commsVolume, range: 0...1, unit: "%", format: "%.0f", displayScale: 100)
        }
        .padding(.trailing, StarfallTheme.Spacing.xxs)
    }
}

private struct TuningSliderRow: View {
    let label: String
    @Binding var value: Float
    let range: ClosedRange<Float>
    let unit: String
    let format: String
    var displayScale: Float = 1.0

    private var formattedValue: String {
        let num = String(format: format, value * displayScale)
        return unit.isEmpty ? num : (unit == "%" ? "\(num)%" : "\(num) \(unit)")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(label)
                    .font(StarfallTheme.Typography.label)
                    .foregroundStyle(StarfallTheme.Colors.inkPrimary)
                Spacer()
                Text(formattedValue)
                    .font(StarfallTheme.Typography.telemetryValue)
                    .foregroundStyle(StarfallTheme.Colors.accentSteel)
            }
            Slider(value: $value, in: range)
                .tint(StarfallTheme.Colors.accentSteel)
        }
    }
}
