import SwiftUI
import simd

struct HoloTouchFlightSticksOverlay: View {
    @ObservedObject var inputManager: ControllerInputManager

    var body: some View {
        VStack {
            Spacer()
            HStack(alignment: .bottom) {
                TouchVirtualStickPad(
                    label: "ATTITUDE",
                    value: $inputManager.touchLeftStick
                )
                Spacer()
                TouchVirtualStickPad(
                    label: inputManager.touchStrafeMode ? "STRAFE" : "THR / ROLL",
                    value: $inputManager.touchRightStick
                )
            }
            .padding(.horizontal, 36)
            .padding(.bottom, 186)
        }
    }
}

private struct TouchVirtualStickPad: View {
    let label: String
    @Binding var value: SIMD2<Float>

    @State private var knobOffset: CGSize = .zero
    private let radius: CGFloat = 52

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                Circle()
                    .fill(StarfallTheme.Colors.panelSurfaceHUD)
                    .frame(width: radius * 2, height: radius * 2)
                Circle()
                    .strokeBorder(StarfallTheme.Colors.hairlineStrong, lineWidth: StarfallTheme.Border.standard)
                    .frame(width: radius * 2, height: radius * 2)
                Circle()
                    .fill(StarfallTheme.Colors.accentSteel.opacity(0.65))
                    .frame(width: 34, height: 34)
                    .overlay {
                        Circle().strokeBorder(StarfallTheme.Colors.focusRing, lineWidth: StarfallTheme.Border.standard)
                    }
                    .offset(knobOffset)
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        let dx = gesture.translation.width
                        let dy = gesture.translation.height
                        let dist = sqrt(dx * dx + dy * dy)
                        let clampedDist = min(radius, dist)
                        let scale = dist > 0.001 ? (clampedDist / dist) : 0.0
                        let cx = dx * scale
                        let cy = dy * scale
                        knobOffset = CGSize(width: cx, height: cy)
                        value = SIMD2<Float>(Float(cx / radius), Float(-cy / radius))
                    }
                    .onEnded { _ in
                        knobOffset = .zero
                        value = .zero
                    }
            )
            Text(label)
                .font(StarfallTheme.Typography.label)
                .foregroundStyle(StarfallTheme.Colors.inkSecondary)
        }
    }
}
