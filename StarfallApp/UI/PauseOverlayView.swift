import SwiftUI

struct PauseOverlayView: View {
    @ObservedObject var menuBridge: MenuControllerBridge
    @ObservedObject var debugMetrics: DebugMetrics
    let systemName: String
    let hullName: String
    let credits: Int
    let onResume: () -> Void
    let onOpenConsole: () -> Void
    let onToggleDebug: () -> Void
    let onSaveCommander: () -> Void

    @State private var focusedIndex: Int = 0
    @FocusState private var isFocused: Bool

    private let items: [(title: String, detail: String)] = [
        ("RESUME FLIGHT", "Return immediately to cockpit controls"),
        ("FLIGHT & AUDIO CONSOLE", "Tune stick curve, 6DOF feel, and 6-bus audio mix"),
        ("DEBUG TELEMETRY", "Toggle FPS, entity count, memory, and input overlay"),
        ("SAVE COMMANDER", "Write an atomic backup snapshot to device storage")
    ]

    var body: some View {
        ZStack {
            StarfallTheme.Colors.canvasVoid.opacity(0.84)
                .ignoresSafeArea()

            StarfallPanelFrame(
                title: "SYS // PAUSED",
                subtitle: systemName.uppercased(),
                tone: .steel,
                isChamfered: true,
                isFocused: true,
                showCornerTicks: true
            ) {
                VStack(alignment: .leading, spacing: StarfallTheme.Spacing.md) {
                    headerTelemetry
                    actionRows
                    footerGlyphs
                }
                .frame(width: 480)
            }
        }
        .focusable()
        .focusEffectDisabled()
        .focused($isFocused)
        .onAppear { isFocused = true }
        .onChange(of: menuBridge.actionTick) { _, _ in
            handleMenuAction(menuBridge.lastAction)
        }
        .onKeyPress(.upArrow) { moveFocus(-1); return .handled }
        .onKeyPress(.downArrow) { moveFocus(1); return .handled }
        .onKeyPress(.return) { executeFocused(); return .handled }
        .onKeyPress(.escape) {
            CockpitAudioManager.shared.playUICancel()
            onResume()
            return .handled
        }
    }

    private var headerTelemetry: some View {
        HStack(spacing: StarfallTheme.Spacing.sm) {
            StarfallTelemetryReadout(label: "HULL", value: hullName.uppercased(), tone: .steel, isCompact: true)
            StarfallTelemetryReadout(label: "CREDITS", value: credits.formatted(.number), unit: "CR", tone: .caution, isCompact: true)
        }
    }

    private var actionRows: some View {
        VStack(spacing: StarfallTheme.Spacing.xs) {
            ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                let isFocused = focusedIndex == idx
                let subtitle = idx == 2
                    ? (debugMetrics.isVisible ? "Currently VISIBLE — tap to hide" : "Currently HIDDEN — tap to show")
                    : item.detail
                StarfallTacticalRow(
                    title: item.title,
                    subtitle: subtitle,
                    tone: idx == 0 ? .nominal : .steel,
                    isSelected: isFocused,
                    isFocused: isFocused
                ) {
                    StarfallTerminalButton(
                        title: idx == 2 ? (debugMetrics.isVisible ? "ON" : "OFF") : "EXEC",
                        tone: idx == 0 ? .nominal : (idx == 2 && debugMetrics.isVisible ? .caution : .steel),
                        isFocused: isFocused,
                        action: {
                            focusedIndex = idx
                            executeFocused()
                        }
                    )
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    focusedIndex = idx
                    executeFocused()
                }
            }
        }
    }

    private var footerGlyphs: some View {
        HStack(spacing: StarfallTheme.Spacing.md) {
            StarfallStatusPip(label: "SIMULATION PAUSED", tone: .caution, isActive: true, isFilled: true)
            Spacer(minLength: 0)
            Text("[D-PAD] NAV   [A] SELECT   [B/MENU] RESUME")
                .font(StarfallTheme.Typography.label)
                .foregroundStyle(StarfallTheme.Colors.inkSecondary)
        }
    }

    private func moveFocus(_ delta: Int) {
        focusedIndex = (focusedIndex + delta + items.count) % items.count
        CockpitAudioManager.shared.playUINavTick()
    }

    private func executeFocused() {
        CockpitAudioManager.shared.playUIConfirm()
        switch focusedIndex {
        case 0: onResume()
        case 1: onOpenConsole()
        case 2: onToggleDebug()
        case 3: onSaveCommander()
        default: break
        }
    }

    private func handleMenuAction(_ action: MenuControllerAction?) {
        switch action {
        case .up: moveFocus(-1)
        case .down: moveFocus(1)
        case .confirm: executeFocused()
        case .cancel, .togglePause:
            CockpitAudioManager.shared.playUICancel()
            onResume()
        default:
            break
        }
    }
}
