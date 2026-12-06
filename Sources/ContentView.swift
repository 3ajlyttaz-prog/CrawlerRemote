import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var ble = BLEManager()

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
        ZStack {
            backgroundLayer

            VStack(spacing: 10) {
                // Верхняя панель статуса
                HStack(spacing: 8) {
                    Text("Crawler-C3 • BLE")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(Color.black.opacity(0.45), in: Capsule())

                    Text(ble.statusText)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(ble.isConnected ? Color.green : Color.red)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background((ble.isConnected ? Color.green : Color.red).opacity(0.22), in: Capsule())

                    Spacer()

                    if ble.isConnected {
                        MotionBlurNumberText(
                            text: "RSSI: \(ble.rssi) дБм",
                            trigger: ble.rssi,
                            maxBlur: 3.0,
                            maxKickX: 4.0
                        )
                        .font(.caption.monospacedDigit().weight(.medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.black.opacity(0.45), in: Capsule())
                    }

                    GlassEffectContainer {
                        Button("СВЯЗЬ") {
                            ble.reconnect()
                        }
                        .font(.caption.weight(.semibold))
                        .buttonStyle(.glass)
                    }
                }

                // Основной блок: газ слева, круиз + телеметрия + руль справа
                HStack(alignment: .center, spacing: 14) {
                    LiquidGlassSlider(
                        value: $manualThrottle,
                        restValue: cruiseEnabled ? cruiseThrottle : 0,
                        isVertical: true
                    )
                    .frame(width: 76, height: 220)
                    .onChange(of: manualThrottle) { _, _ in syncBLE() }

                    VStack(spacing: 10) {
                        // Верхняя строка: круиз и телеметрия
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text("Круиз-контроль")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.secondary)
                                        Text(cruiseLabel)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    MotionBlurNumberText(
                                        text: signed(cruiseThrottle),
                                        trigger: cruiseThrottle,
                                        maxBlur: 5.5,
                                        maxKickX: 7.0
                                    )
                                    .font(.title2.bold().monospacedDigit())
                                    .foregroundStyle(.blue)
                                }

                                GlassEffectContainer(spacing: 8) {
                                    HStack(spacing: 8) {
                                        Button("-10") {
                                            cruiseThrottle = max(-100, cruiseThrottle - 10)
                                            cruiseEnabled = true
                                            syncBLE()
                                        }
                                        .buttonStyle(.glass)

                                        Button("+10") {
                                            cruiseThrottle = min(100, cruiseThrottle + 10)
                                            cruiseEnabled = true
                                            syncBLE()
                                        }
                                        .buttonStyle(.glass)

                                        Button("КРУИЗ") {
                                            cruiseEnabled.toggle()
                                            if cruiseEnabled && cruiseThrottle == 0 {
                                                cruiseThrottle = 20
                                            }
                                            syncBLE()
                                        }
                                        .buttonStyle(.glassProminent)
                                        .tint(cruiseEnabled ? .blue : .gray.opacity(0.35))

                                        Button("СКЛОН") {
                                            slopeHoldEnabled.toggle()
                                            if slopeHoldEnabled {
                                                cruiseEnabled = false
                                                manualThrottle = 0
                                            }
                                            syncBLE()
                                        }
                                        .buttonStyle(.glassProminent)
                                        .tint(slopeHoldEnabled ? .orange : .gray.opacity(0.35))
                                    }
                                    .font(.caption.weight(.semibold))
                                }
                            }
                            .padding(10)
                            .background(Color.black.opacity(0.42), in: RoundedRectangle(cornerRadius: 20, style: .continuous))

                            VStack(spacing: 8) {
                                telemetryCard(title: "Газ", value: effectiveThrottle)
                                telemetryCard(title: "Руль", value: effectiveSteer)
                            }
                            .frame(width: 155)
                        }

                        // Триммер руля
                        HStack {
                            Spacer()
                            HStack(spacing: 10) {
                                MotionBlurNumberText(
                                    text: "Триммер: \(signed(steerTrim))",
                                    trigger: steerTrim,
                                    maxBlur: 3.5,
                                    maxKickX: 5.0
                                )
                                .font(.caption.monospacedDigit().weight(.medium))
                                .foregroundStyle(.secondary)

                                GlassEffectContainer(spacing: 6) {
                                    HStack(spacing: 6) {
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
                                    .font(.caption.weight(.bold))
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.black.opacity(0.42), in: Capsule())
                        }

                        // Ползунок руля справа снизу
                        HStack {
                            Spacer()
                            LiquidGlassSlider(
                                value: $manualSteer,
                                restValue: 0,
                                isVertical: false
                            )
                            .frame(width: 240, height: 68)
                            .onChange(of: manualSteer) { _, _ in syncBLE() }
                        }
                    }
                }
            }
            .padding(14)
            .background(Color.black.opacity(0.30), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(Color.white.opacity(0.14), lineWidth: 1)
            )
            .padding(8)
        }
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private var backgroundLayer: some View {
        GeometryReader { geo in
            ZStack {
                Color.black

                if let uiImage = loadBundledWallpaper() {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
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
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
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
            return slopeHoldEnabled ? "Круиз + удержание" : "Круиз активен"
        }
        return slopeHoldEnabled ? "Удержание на склоне" : "Выключен"
    }

    private func signed(_ v: Int) -> String {
        v > 0 ? "+\(v)" : "\(v)"
    }

    private func telemetryCard(title: String, value: Int) -> some View {
        let pulse = calcPulse(value)
        return HStack {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            VStack(alignment: .trailing, spacing: 0) {
                MotionBlurNumberText(
                    text: signed(value),
                    trigger: value,
                    maxBlur: 5.5,
                    maxKickX: 7.0
                )
                .font(.headline.bold().monospacedDigit())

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
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.black.opacity(0.42), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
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

    @State private var isDragging = false
    @State private var visualNorm: CGFloat = 0
    @State private var lastSign: Int = 0

    private let trackThick: CGFloat = 15
    private let idleW: CGFloat = 24
    private let idleL: CGFloat = 36
    private let activeW: CGFloat = 42
    private let activeL: CGFloat = 58

    private let hapticLight = UIImpactFeedbackGenerator(style: .light)

    var body: some View {
        GeometryReader { geo in
            let length = isVertical ? geo.size.height : geo.size.width
            let maxTravel = max(16, (length - activeL) / 2 - 6)
            let trackLen = maxTravel * 2 + idleL - 4
            let offsetPx = (isVertical ? -visualNorm : visualNorm) * maxTravel

            let curW = isDragging ? activeW : idleW
            let curL = isDragging ? activeL : idleL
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
                    .fill(isDragging ? Color.clear : Color.white)
                    .frame(width: thumbWidth, height: thumbHeight)
                    .glassEffect(isDragging ? .clear.interactive() : .identity, in: .capsule)
                    .shadow(
                        color: .black.opacity(isDragging ? 0.48 : 0.32),
                        radius: isDragging ? 10 : 4,
                        y: isDragging ? 5 : 2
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
                        if !isDragging {
                            hapticLight.impactOccurred(intensity: 0.8)
                            withAnimation(.spring(response: 0.24, dampingFraction: 0.68)) {
                                isDragging = true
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
                            isDragging = false
                            visualNorm = CGFloat(restValue) / 100.0
                        }
                    }
            )
            .onChange(of: restValue) { _, newRest in
                if !isDragging {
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
