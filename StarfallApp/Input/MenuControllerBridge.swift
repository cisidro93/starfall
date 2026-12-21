import Foundation
import GameController

enum MenuControllerAction: Equatable, Sendable {
    case prevTab
    case nextTab
    case up
    case down
    case left
    case right
    case confirm
    case cancel
    case togglePause
}

/// Bridges `GCController` inputs cleanly into SwiftUI menu overlays
/// (Starport Services, Holo-Map, and Pause Menu) with repeat-guarded D-pad/stick navigation.
@MainActor
final class MenuControllerBridge: ObservableObject {
    @Published private(set) var actionTick: Int = 0
    @Published private(set) var lastAction: MenuControllerAction?

    private var prevLB = false
    private var prevRB = false
    private var prevA = false
    private var prevB = false
    private var prevY = false
    private var prevMenu = false
    private var lastRepeatDir: MenuControllerAction?
    private var nextRepeatTime: TimeInterval = 0.0

    func poll(controller: GCController?) {
        guard let pad = controller?.extendedGamepad else { return }
        let now = ProcessInfo.processInfo.systemUptime

        let lb = pad.leftShoulder.isPressed
        if lb && !prevLB { emit(.prevTab) }
        prevLB = lb

        let rb = pad.rightShoulder.isPressed
        if rb && !prevRB { emit(.nextTab) }
        prevRB = rb

        let a = pad.buttonA.isPressed
        if a && !prevA { emit(.confirm) }
        prevA = a

        let b = pad.buttonB.isPressed
        if b && !prevB { emit(.cancel) }
        prevB = b

        let y = pad.buttonY.isPressed
        if y && !prevY { emit(.cancel) }
        prevY = y

        let menu = pad.buttonMenu.isPressed
        if menu && !prevMenu { emit(.togglePause) }
        prevMenu = menu

        let dir = activeDirection(pad: pad)
        if let dir {
            if dir != lastRepeatDir {
                lastRepeatDir = dir
                nextRepeatTime = now + 0.30
                emit(dir)
            } else if now >= nextRepeatTime {
                nextRepeatTime = now + 0.16
                emit(dir)
            }
        } else {
            lastRepeatDir = nil
        }
    }

    func resetEdgeState() {
        prevLB = false
        prevRB = false
        prevA = false
        prevB = false
        prevY = false
        prevMenu = false
        lastRepeatDir = nil
    }

    private func activeDirection(pad: GCExtendedGamepad) -> MenuControllerAction? {
        if pad.dpad.up.isPressed || pad.leftThumbstick.yAxis.value > 0.65 { return .up }
        if pad.dpad.down.isPressed || pad.leftThumbstick.yAxis.value < -0.65 { return .down }
        if pad.dpad.left.isPressed || pad.leftThumbstick.xAxis.value < -0.65 { return .left }
        if pad.dpad.right.isPressed || pad.leftThumbstick.xAxis.value > 0.65 { return .right }
        return nil
    }

    private func emit(_ action: MenuControllerAction) {
        lastAction = action
        actionTick &+= 1
    }
}
