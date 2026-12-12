import Foundation
import GameController
import Combine

final class GamepadManager: ObservableObject {
    @Published var isConnected = false
    @Published var controllerName = ""
    @Published var throttle: Int = 0
    @Published var steer: Int = 0

    var onToggleCruise: (() -> Void)?
    var onToggleSlope: (() -> Void)?
    var onAdjustCruise: ((Int) -> Void)?
    var onAdjustTrim: ((Int) -> Void)?
    var onResetTrim: (() -> Void)?

    private var currentController: GCController?
    private var pollTimer: Timer?

    init() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(controllerDidConnect),
            name: .GCControllerDidConnect,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(controllerDidDisconnect),
            name: .GCControllerDidDisconnect,
            object: nil
        )

        if let existing = GCController.controllers().first {
            attach(existing)
        }
    }

    deinit {
        pollTimer?.invalidate()
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func controllerDidConnect(_ note: Notification) {
        guard let controller = note.object as? GCController else { return }
        attach(controller)
    }

    @objc private func controllerDidDisconnect(_ note: Notification) {
        guard let controller = note.object as? GCController,
              controller == currentController else { return }
        pollTimer?.invalidate()
        pollTimer = nil
        currentController = nil
        isConnected = false
        controllerName = ""
        throttle = 0
        steer = 0
    }

    private func attach(_ controller: GCController) {
        currentController = controller
        isConnected = true
        controllerName = controller.vendorName ?? "Gamepad"

        if let pad = controller.extendedGamepad {
            pad.buttonA.pressedChangedHandler = { [weak self] _, _, pressed in
                if pressed { DispatchQueue.main.async { self?.onToggleCruise?() } }
            }
            pad.buttonB.pressedChangedHandler = { [weak self] _, _, pressed in
                if pressed { DispatchQueue.main.async { self?.onToggleSlope?() } }
            }
            pad.leftShoulder.pressedChangedHandler = { [weak self] _, _, pressed in
                if pressed { DispatchQueue.main.async { self?.onAdjustCruise?(-10) } }
            }
            pad.rightShoulder.pressedChangedHandler = { [weak self] _, _, pressed in
                if pressed { DispatchQueue.main.async { self?.onAdjustCruise?(10) } }
            }
            pad.dpad.left.pressedChangedHandler = { [weak self] _, _, pressed in
                if pressed { DispatchQueue.main.async { self?.onAdjustTrim?(-2) } }
            }
            pad.dpad.right.pressedChangedHandler = { [weak self] _, _, pressed in
                if pressed { DispatchQueue.main.async { self?.onAdjustTrim?(2) } }
            }
            pad.dpad.down.pressedChangedHandler = { [weak self] _, _, pressed in
                if pressed { DispatchQueue.main.async { self?.onResetTrim?() } }
            }
        }

        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            self?.readAxes()
        }
    }

    private func applyDeadzone(_ value: Float, zone: Float = 0.08) -> Float {
        if abs(value) < zone { return 0 }
        let sign: Float = value >= 0 ? 1 : -1
        return sign * ((abs(value) - zone) / (1.0 - zone))
    }

    private func readAxes() {
        guard let pad = currentController?.extendedGamepad else { return }

        // Правый стик: вверх/вниз = газ, влево/вправо = руль; по диагонали работают оба канала
        let rawT = applyDeadzone(pad.rightThumbstick.yAxis.value, zone: 0.08)
        let rawS = applyDeadzone(pad.rightThumbstick.xAxis.value, zone: 0.08)

        let newT = Int((max(-1, min(1, rawT)) * 100).rounded())
        let newS = Int((max(-1, min(1, rawS)) * 100).rounded())

        if newT != throttle { throttle = newT }
        if newS != steer { steer = newS }
    }
}
