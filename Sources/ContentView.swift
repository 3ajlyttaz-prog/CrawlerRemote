import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var ble = BLEManager()
    @StateObject private var gamepad = GamepadManager()

    @State private var manualThrottle: Int = 0
    @State private var manualSteer: Int = 0
    @State private var cruiseThrottle: Int = 0
    @State private var cruiseEnabled = false
    @State private var slopeHoldEnabled = false
    @State private var steerTrim: Int = 0

    private var effectiveThrottle: Int {
        if manualThrottle != 0 { return manualThrottle }
        if cruiseEnabled { return cruiseThrottle }
        return 0
    }

    private var effectiveSteer: Int {
        max(-100, min(100, manualSteer + steerTrim))
    }

    private func calcPulse(_ v: Int) -> Int {
        Int((1500.0 + (Double(v) / 100.0) * 500.0).rounded())
    }

    private func syncBLE() {
        ble.updateControl(throttle: effectiveThrottle, steer: effectiveSteer)
    }

    var body: some View {
        GeometryReader { geo in
            let safeW = max(320, geo.size.width - geo.safeAreaInsets.leading - geo.safeAreaInsets.trailing - 16)
            let safeH = max(240, geo.size.height - geo.safeAreaInsets.top - geo.safeAreaInsets.bottom - 12)
            let panelW = min(safeW, 700)
            let panelH = min(safeH, 336)
            let sliderH = max(135, min(200, panelH - 72))
            let steerW = max(165, min(230, panelW * 0.34))

            ZStack {
                backgroundLayer(size: geo.size)

                VStack(spacing: 8) {
                    // Верхняя панель статуса
                    HStack(spacing: 6) {
                        Text("Crawler-C3 • BLE")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.black.opacity(0.45), in: Capsule())

                        Text(ble.statusText)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(ble.isConnected ? Color.green : Color.red)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background((ble.isConnected ? Color.green : Color.red).opacity(0.22), in: Capsule())

                        if gamepad.isConnected {
                            Label("PAD", systemImage: "gamecontroller.fill")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.cyan)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(Color.cyan.opacity(0.20), in: Capsule())
                        }

                        Spacer(minLength: 4)

                        if ble.isConnected {
                            MotionBlurNumberText(
                                text: "RSSI: \(ble.rssi) дБм",
                                trigger: ble.rssi,
                                maxBlur: 3.0,
                                maxKickX: 4.0
                            )
                            .font(.caption2.monospacedDigit().weight(.medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(Color.black.opacity(0.45), in: Capsule())
                        }

                        GlassEffectContainer {
                            Button("СВЯЗЬ") {
                                ble.reconnect()
                            }
                            .font(.caption2.weight(.semibold))
                            .buttonStyle(.glass)
                        }
                    }

                    // Основной блок: газ слева, круиз + телеметрия + руль справа
                    HStack(alignment: .center, spacing: 10) {
                        LiquidGlassSlider(
                            value: $manualThrottle,
                            restValue: cruiseEnabled ? cruiseThrottle : 0,
                            isVertical: true
                        )
                        .frame(width: 64, height: sliderH)
                        .onChange(of: manualThrottle) { _, _ in syncBLE() }

                        VStack(spacing: 8) {
                            HStack(spacing: 8) {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text("Круиз-контроль")
                                                .font(.caption2.weight(.semibold))
                                                .foregroundStyle(.secondary)
                                            Text(cruiseLabel)
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }
                                        Spacer(minLength: 4)
                                        MotionBlurNumberText(
                                            text: signed(cruiseThrottle),
                                            trigger: cruiseThrottle,
                                            maxBlur: 5.5,
                                            maxKickX: 7.0
                                        )
                                        .font(.title3.bold().monospacedDigit())
                                        .foregroundStyle(.blue)
                                    }

                                    GlassEffectContainer(spacing: 6) {
                                        HStack(spacing: 6) {
                                            Button("-10") {
                                                adjustCruise(-10)
                                            }
                                            .buttonStyle(.glass)

                                            Button("+10") {
                                                adjustCruise(10)
                                            }
                                            .buttonStyle(.glass)

                                            Button("КРУИЗ") {
                                                toggleCruise()
                                            }
                                            .buttonStyle(.glassProminent)
                                            .tint(cruiseEnabled ? .blue : .gray.opacity(0.35))

                                            Button("СКЛОН") {
                                                toggleSlope()
                                            }
                                            .buttonStyle(.glassProminent)
                                            .tint(slopeHoldEnabled ? .orange : .gray.opacity(0.35))
                                        }
                                        .font(.caption2.weight(.semibold))
                                    }
                                }
                                .padding(8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.black.opacity(0.42), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                                VStack(spacing: 6) {
                                    telemetryCard(title: "Газ", value: effectiveThrottle)
                                    telemetryCard(title: "Руль", value: effectiveSteer)
                                }
                                .frame(width: min(148, max(124, panelW * 0.22)))
                            }

                            // Триммер и ползунок руля в компактном ряду
                            HStack(spacing: 10) {
                                HStack(spacing: 6) {
                                    MotionBlurNumberText(
                                        text: "Трим: \(signed(steerTrim))",
                                        trigger: steerTrim,
                                        maxBlur: 3.5,
                                        maxKickX: 5.0
                                    )
                                    .font(.caption2.monospacedDigit().weight(.medium))
                                    .foregroundStyle(.secondary)

                                    GlassEffectContainer(spacing: 4) {
                                        HStack(spacing: 4) {
                                            Button("◀") {
                                                steerTrim = max(-30, steerTrim - 2)
                                                syncBLE()
                                            }
                                            .buttonStyle(.glass)

                                            Button("0") {
                                                steerTrim = 0
                                                syncBLE()
                                            }
                                            .buttonStyle(.glass)

                                            Button("▶") {
                                                steerTrim = min(30, steerTrim + 2)
                                                syncBLE()
                                            }
                                            .buttonStyle(.glass)
                                        }
                                        .font(.caption2.weight(.bold))
                                    }
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(Color.black.opacity(0.42), in: Capsule())

                                Spacer(minLength: 4)

                                LiquidGlassSlider(
                                    value: $manualSteer,
                                    restValue: 0,
                                    isVertical: false
                                )
                                .frame(width: steerW, height: 54)
                                .onChange(of: manualSteer) { _, _ in syncBLE() }
                            }
                        }
                    }
                }
                .padding(12)
                .frame(width: panelW, height: panelH)
                .background(Color.black.opacity(0.32), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .stroke(Color.white.opacity(0.14), lineWidth: 1)
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .preferredColorScheme(.dark)
        .onAppear {
            gamepad.onToggleCruise = { toggleCruise() }
            gamepad.onToggleSlope = { toggleSlope() }
            gamepad.onAdjustCruise = { delta in adjustCruise(delta) }
            gamepad.onAdjustTrim = { delta in
                steerTrim = max(-30, min(30, steerTrim + delta))
                syncBLE()
            }
            gamepad.onResetTrim = {
                steerTrim = 0
                syncBLE()
            }
        }
        .onChange(of: gamepad.throttle) { _, newVal in
            manualThrottle = newVal
            syncBLE()
        }
        .onChange(of: gamepad.steer) { _, newVal in
            manualSteer = newVal
            syncBLE()
        }
    }

    private func adjustCruise(_ delta: Int) {
        cruiseThrottle = max(-100, min(100, cruiseThrottle + delta))
        cruiseEnabled = true
        syncBLE()
    }

    private func toggleCruise() {
        cruiseEnabled.toggle()
        if cruiseEnabled && cruiseThrottle == 0 {
            cruiseThrottle = 20
        }
        syncBLE()
    }

    private func toggleSlope() {
        slopeHoldEnabled.toggle()
        if slopeHoldEnabled {
            cruiseEnabled = false
            manualThrottle = 0
        }
        syncBLE()
    }

    @ViewBuilder
    private func backgroundLayer(size: CGSize) -> some View {
        ZStack {
            Color.black

            if let uiImage = loadBundledWallpaper() {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size.width, height: size.height)
                    .clipped()
                    .opacity(0.55)
            }

            LinearGradient(
                colors: [
                    Color.black.opacity(0.55),
                    Color.black.opacity(0.32),
                    Color.black.opacity(0.62)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .frame(width: size.width, height: size.height)
    }

    private func loadBundledWallpaper() -> UIImage? {
        if let url = Bundle.main.url(forResource: "Wallpaper", withExtension: "jpg"),
           let img = UIImage(contentsOfFile: url.path) {
            return img
        }
        return UIImage(named: "Wallpaper")
    }

    private var cruiseLabel: String {
        if cruiseEnabled {
            return slopeHoldEnabled ? "Круиз + склон" : "Круиз активен"
        }
        return slopeHoldEnabled ? "Удержание склона" : "Выключен"
    }

    private func signed(_ v: Int) -> String {
        v > 0 ? "+\(v)" : "\(v)"
    }

    private func telemetryCard(title: String, value: Int) -> some View {
        let pulse = calcPulse(value)
        return HStack(spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Spacer(minLength: 2)
            VStack(alignment: .trailing, spacing: 0) {
                MotionBlurNumberText(
                    text: signed(value),
                    trigger: value,
                    maxBlur: 5.5,
                    maxKickX: 7.0
                )
                .font(.subheadline.bold().monospacedDigit())

                MotionBlurNumberText(
                    text: "\(pulse) мкс",
                    trigger: pulse,
                    maxBlur: 6.5,
                    maxKickX: 8.5
                )
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Color.black.opacity(0.42), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

// Числовой текст с эффектом motion blur при быстром изменении значения
struct MotionBlurNumberText: View {
    let text: String
    let trigger: Int
    var maxBlur: CGFloat = 6.0
    var maxKickX: CGFloat = 8.0

    @State private var blurRadius: CGFloat = 0
    @State private var kickOffsetX: CGFloat = 0
    @State private var settleTask: Task<Void, Never>?

    var body: some View {
        Text(text)
            .contentTransition(.numericText())
            .scaleEffect(x: 1.0 + blurRadius * 0.04, y: max(0.88, 1.0 - blurRadius * 0.015))
            .offset(x: kickOffsetX)
            .blur(radius: blurRadius, opaque: false)
            .onChange(of: trigger) { oldValue, newValue in
                let delta = CGFloat(abs(newValue - oldValue))
                let intensity = min(1.0, delta / 35.0)
                let dir: CGFloat = newValue >= oldValue ? 1.0 : -1.0

                settleTask?.cancel()

                withAnimation(.interactiveSpring(response: 0.09, dampingFraction: 0.85)) {
                    blurRadius = max(0.8, intensity * maxBlur)
                    kickOffsetX = dir * max(1.5, intensity * maxKickX)
                }

                settleTask = Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(75))
                    guard !Task.isCancelled else { return }
                    withAnimation(.easeOut(duration: 0.18)) {
                        blurRadius = 0
                        kickOffsetX = 0
                    }
                }
            }
    }
}

// Нативный ползунок с настоящим системным iOS 26 Liquid Glass и пружинным возвратом
struct LiquidGlassSlider: View {
    @Binding var value: Int
    var restValue: Int = 0
    let isVertical: Bool

    @State private var isTouchDragging = false
    @State private var visualNorm: CGFloat = 0
    @State private var lastSign: Int = 0

    private let trackThick: CGFloat = 14
    private let idleW: CGFloat = 22
    private let idleL: CGFloat = 34
    private let activeW: CGFloat = 40
    private let activeL: CGFloat = 54

    private let hapticLight = UIImpactFeedbackGenerator(style: .light)

    private var isEngaged: Bool {
        isTouchDragging || value != 0
    }

    var body: some View {
        GeometryReader { geo in
            let length = isVertical ? geo.size.height : geo.size.width
            let maxTravel = max(14, (length - activeL) / 2 - 5)
            let trackLen = maxTravel * 2 + idleL - 4
            let offsetPx = (isVertical ? -visualNorm : visualNorm) * maxTravel

            let curW = isEngaged ? activeW : idleW
            let curL = isEngaged ? activeL : idleL
            let thumbWidth  = isVertical ? curW : curL
            let thumbHeight = isVertical ? curL : curW

            ZStack {
                Capsule()
                    .fill(Color.white.opacity(0.24))
                    .frame(
                        width: isVertical ? trackThick : trackLen,
                        height: isVertical ? trackLen : trackThick
                    )
                    .overlay(
                        Capsule()
                            .fill(Color.white.opacity(0.36))
                            .frame(
                                width: isVertical ? 8 : 2,
                                height: isVertical ? 2 : 8
                            )
                    )

                Capsule()
                    .fill(isEngaged ? Color.clear : Color.white)
                    .frame(width: thumbWidth, height: thumbHeight)
                    .glassEffect(isEngaged ? .clear.interactive() : .identity, in: .capsule)
                    .shadow(
                        color: .black.opacity(isEngaged ? 0.48 : 0.32),
                        radius: isEngaged ? 10 : 4,
                        y: isEngaged ? 5 : 2
                    )
                    .offset(
                        x: isVertical ? 0 : offsetPx,
                        y: isVertical ? offsetPx : 0
                    )
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        if !isTouchDragging {
                            hapticLight.impactOccurred(intensity: 0.8)
                            withAnimation(.spring(response: 0.24, dampingFraction: 0.68)) {
                                isTouchDragging = true
                            }
                        }
                        let center = length / 2
                        let coord = isVertical ? drag.location.y : drag.location.x
                        let raw = isVertical ? (center - coord) / maxTravel : (coord - center) / maxTravel
                        let clamped = max(-1, min(1, raw))
                        visualNorm = clamped

                        let newInt = Int((clamped * 100).rounded())
                        if newInt != value {
                            let sgn = newInt == 0 ? 0 : (newInt > 0 ? 1 : -1)
                            if sgn == 0 && lastSign != 0 {
                                hapticLight.impactOccurred(intensity: 0.5)
                            }
                            lastSign = sgn
                            value = newInt
                        }
                    }
                    .onEnded { _ in
                        value = 0
                        lastSign = 0
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
                            isTouchDragging = false
                            visualNorm = CGFloat(restValue) / 100.0
                        }
                    }
            )
            .onChange(of: value) { _, newVal in
                guard !isTouchDragging else { return }
                withAnimation(.interactiveSpring(response: 0.14, dampingFraction: 0.78)) {
                    visualNorm = newVal == 0 ? CGFloat(restValue) / 100.0 : CGFloat(newVal) / 100.0
                }
            }
            .onChange(of: restValue) { _, newRest in
                if !isEngaged {
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.78)) {
                        visualNorm = CGFloat(newRest) / 100.0
                    }
                }
            }
            .onAppear {
                visualNorm = CGFloat(restValue) / 100.0
            }
        }
    }
}
