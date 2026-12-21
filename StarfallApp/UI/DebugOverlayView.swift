import Foundation
import SwiftUI
import RealityKit
import Darwin

@MainActor
final class DebugMetrics: ObservableObject {
    @Published var fpsText: String = "60.0 FPS"
    @Published var frameTimeText: String = "16.7 ms"
    @Published var entityCountText: String = "0"
    @Published var memoryText: String = "-- MB"
    @Published var thermalText: String = "Nominal"
    @Published var isWithinFrameBudget: Bool = true
    @Published var isVisible: Bool = false
    @Published var isExpanded: Bool = false
    @Published var hud = FlightHUDTelemetry()

    private var smoothedDelta: Double = 1.0 / 60.0
    private var hudAccumulator: Double = 0.0
    private var statsAccumulator: Double = 0.0

    /// Returns true at ~20 Hz so callers can skip expensive telemetry assembly on intermediate frames.
    func shouldSampleHUD(deltaTime: TimeInterval) -> Bool {
        let clampedDelta = min(max(deltaTime, 0.001), 0.25)
        hudAccumulator += clampedDelta
        guard hudAccumulator >= 0.05 else { return false }
        hudAccumulator = 0.0
        return true
    }

    func recordFrame(deltaTime: TimeInterval, rootEntity: Entity, latestHUD: FlightHUDTelemetry?) {
        let clampedDelta = min(max(deltaTime, 0.001), 0.25)
        smoothedDelta = smoothedDelta * 0.9 + clampedDelta * 0.1
        statsAccumulator += clampedDelta

        if let latestHUD {
            hud = latestHUD
        }

        guard statsAccumulator >= 0.20 else { return }
        statsAccumulator = 0.0

        let fps = 1.0 / max(smoothedDelta, 0.0001)
        let ms = smoothedDelta * 1000.0
        fpsText = String(format: "%.1f FPS", fps)
        frameTimeText = String(format: "%.2f ms", ms)
        isWithinFrameBudget = ms <= 17.5

        if isExpanded {
            let count = Self.countEntities(in: rootEntity)
            entityCountText = "\(count)"
            memoryText = Self.readMemoryString()
            thermalText = Self.thermalStateString(ProcessInfo.processInfo.thermalState)
        }
    }

    private static func countEntities(in entity: Entity) -> Int {
        var total = 1
        for child in entity.children {
            total += countEntities(in: child)
        }
        return total
    }

    private static func readMemoryString() -> String {
        var usage = rusage()
        let rssMB: Double
        if getrusage(RUSAGE_SELF, &usage) == 0 {
            rssMB = Double(usage.ru_maxrss) / (1024.0 * 1024.0)
        } else {
            rssMB = 0
        }
        let availBytes = os_proc_available_memory()
        let availGB = Double(availBytes) / (1024.0 * 1024.0 * 1024.0)
        if rssMB > 0 && availBytes > 0 {
            return String(format: "%.0f MB (%.1f GB free)", rssMB, availGB)
        } else if availBytes > 0 {
            return String(format: "%.2f GB free", availGB)
        } else {
            return String(format: "%.0f MB", rssMB)
        }
    }

    private static func thermalStateString(_ state: ProcessInfo.ThermalState) -> String {
        switch state {
        case .nominal: return "Nominal"
        case .fair: return "Fair"
        case .serious: return "Serious"
        case .critical: return "Critical"
        @unknown default: return "Unknown"
        }
    }
}

struct DebugOverlayView: View {
    @ObservedObject var metrics: DebugMetrics
    @ObservedObject var inputManager: ControllerInputManager
    @Binding var showSolSheet: Bool

    private var budgetTone: StarfallTone {
        metrics.isWithinFrameBudget ? .nominal : .caution
    }

    private var virtualPadButtonLabel: String {
        inputManager.isUsingVirtualController ? "HIDE PAD" : "TOUCH PAD"
    }

    private var toggleExpandLabel: String {
        metrics.isExpanded ? "HIDE" : "DIAG"
    }

    var body: some View {
        StarfallPanelFrame(
            tone: budgetTone,
            isHUD: true,
            isChamfered: false,
            showCornerTicks: true
        ) {
            VStack(alignment: .leading, spacing: StarfallTheme.Spacing.xs) {
                headerRow
                if metrics.isExpanded {
                    expandedSection
                }
            }
        }
        .frame(width: metrics.isExpanded ? 380 : 292, alignment: .leading)
    }

    private var headerRow: some View {
        HStack(spacing: StarfallTheme.Spacing.xs) {
            StarfallStatusPip(label: metrics.fpsText, tone: budgetTone, isActive: true, isFilled: true)
            Text(metrics.frameTimeText)
                .font(StarfallTheme.Typography.label)
                .foregroundStyle(StarfallTheme.Colors.inkSecondary)
            Spacer(minLength: 0)
            StarfallTerminalButton(
                title: virtualPadButtonLabel,
                tone: inputManager.isUsingVirtualController ? .nominal : .steel,
                isSelected: inputManager.isUsingVirtualController,
                action: { inputManager.toggleVirtualController() }
            )
            StarfallTerminalButton(
                title: toggleExpandLabel,
                tone: .neutral,
                action: { metrics.isExpanded.toggle() }
            )
        }
    }

    private var expandedSection: some View {
        VStack(alignment: .leading, spacing: StarfallTheme.Spacing.xs) {
            Rectangle().fill(StarfallTheme.Colors.hairline).frame(height: StarfallTheme.Border.thin)
            DebugMetricRow(label: "ENTITIES", value: metrics.entityCountText)
            DebugMetricRow(label: "MEMORY", value: metrics.memoryText)
            DebugMetricRow(label: "THERMAL", value: metrics.thermalText)

            Rectangle().fill(StarfallTheme.Colors.hairline).frame(height: StarfallTheme.Border.thin)
            InputTelemetrySection(
                statusText: inputManager.controllerStatusText,
                state: inputManager.state,
                recentLogs: inputManager.recentLogs
            )

            Rectangle().fill(StarfallTheme.Colors.hairline).frame(height: StarfallTheme.Border.thin)
            HStack(spacing: StarfallTheme.Spacing.xs) {
                StarfallTerminalButton(
                    title: "NAV CHART [Y]",
                    tone: .steel,
                    action: { showSolSheet = true }
                )
                StarfallTerminalButton(
                    title: "CLOSE HUD",
                    tone: .caution,
                    action: { metrics.isVisible = false }
                )
            }
        }
    }
}

private struct InputTelemetrySection: View {
    let statusText: String
    let state: InputStateComponent
    let recentLogs: [String]

    private var rotAxesText: String {
        String(format: "P:%+.2f R:%+.2f Y:%+.2f", state.pitch, state.roll, state.yaw)
    }

    private var thrAxesText: String {
        let thrPct = Int((state.throttle * 100.0).rounded())
        return String(format: "LAT:%+.2f VRT:%+.2f THR:%d%%", state.lateralThrust, state.verticalThrust, thrPct)
    }

    private var flagsText: String {
        let fa = state.flightAssistEnabled ? "FA:ON" : "FA:OFF"
        let hp = state.hardpointsDeployed ? "HP:OUT" : "HP:IN"
        let gear = state.landingGearDeployed ? "GR:DN" : "GR:UP"
        let scoop = state.cargoScoopDeployed ? "SC:ON" : "SC:OF"
        return "\(fa) \(hp) \(gear) \(scoop)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            DebugMetricRow(label: "PAD", value: statusText)
            DebugMetricRow(label: "ATTITUDE", value: rotAxesText)
            DebugMetricRow(label: "THRUST", value: thrAxesText)
            DebugMetricRow(label: "SYSTEMS", value: flagsText)

            if !recentLogs.isEmpty {
                Text("INPUT LOG")
                    .font(StarfallTheme.Typography.label)
                    .foregroundStyle(StarfallTheme.Colors.accentSteel)
                    .padding(.top, 2)
                ForEach(Array(recentLogs.prefix(3).enumerated()), id: \.offset) { item in
                    Text("> \(item.element)")
                        .font(StarfallTheme.Typography.body)
                        .foregroundStyle(StarfallTheme.Colors.inkSecondary)
                        .lineLimit(1)
                }
            }
        }
    }
}

private struct DebugMetricRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(spacing: StarfallTheme.Spacing.sm) {
            Text(label)
                .font(StarfallTheme.Typography.label)
                .foregroundStyle(StarfallTheme.Colors.inkMuted)
                .frame(width: 78, alignment: .leading)
            Text(value)
                .font(StarfallTheme.Typography.telemetryValue)
                .foregroundStyle(StarfallTheme.Colors.inkPrimary)
                .lineLimit(1)
        }
    }
}
