import Foundation
import CoreBluetooth
import Combine

final class BLEManager: NSObject, ObservableObject {
    static let serviceUUID = CBUUID(string: "6E400001-B5A3-F393-E0A9-E50E24DCCA9E")
    static let ctrlUUID    = CBUUID(string: "6E400002-B5A3-F393-E0A9-E50E24DCCA9E")

    @Published var isConnected = false
    @Published var statusText = "ПОИСК..."
    @Published var rssi: Int = 0

    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var ctrlChar: CBCharacteristic?

    private var lastThrottle: Int8 = 0
    private var lastSteer: Int8 = 0
    private var sendTimer: Timer?
    private var rssiTimer: Timer?

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
    }

    func reconnect() {
        if let p = peripheral {
            central.cancelPeripheralConnection(p)
        }
        startScan()
    }

    func startScan() {
        guard central.state == .poweredOn else { return }
        isConnected = false
        statusText = "ПОИСК..."
        central.scanForPeripherals(withServices: [Self.serviceUUID], options: [
            CBCentralManagerScanOptionAllowDuplicatesKey: false
        ])
    }

    func updateControl(throttle: Int, steer: Int) {
        lastThrottle = Int8(max(-100, min(100, throttle)))
        lastSteer = Int8(max(-100, min(100, steer)))
        sendPacketNow()
    }

    private func sendPacketNow() {
        guard isConnected, let p = peripheral, let ch = ctrlChar else { return }
        let bytes: [UInt8] = [
            UInt8(bitPattern: lastThrottle),
            UInt8(bitPattern: lastSteer)
        ]
        p.writeValue(Data(bytes), for: ch, type: .withoutResponse)
    }

    private func startHeartbeat() {
        stopHeartbeat()
        sendTimer = Timer.scheduledTimer(withTimeInterval: 0.045, repeats: true) { [weak self] _ in
            self?.sendPacketNow()
        }
        rssiTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.peripheral?.readRSSI()
        }
    }

    private func stopHeartbeat() {
        sendTimer?.invalidate()
        sendTimer = nil
        rssiTimer?.invalidate()
        rssiTimer = nil
    }
}

extension BLEManager: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            startScan()
        case .poweredOff:
            statusText = "BT ВЫКЛ"
            isConnected = false
        case .unauthorized:
            statusText = "НЕТ ДОСТУПА BT"
            isConnected = false
        default:
            statusText = "ОЖИДАНИЕ"
        }
    }

    func centralManager(_ central: CBCentralManager,
                        didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any],
                        rssi RSSI: NSNumber) {
        self.peripheral = peripheral
        self.rssi = RSSI.intValue
        statusText = "ПОДКЛЮЧЕНИЕ..."
        central.stopScan()
        peripheral.delegate = self
        central.connect(peripheral, options: nil)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices([Self.serviceUUID])
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        stopHeartbeat()
        ctrlChar = nil
        isConnected = false
        startScan()
    }
}

extension BLEManager: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let services = peripheral.services else { return }
        for service in services where service.uuid == Self.serviceUUID {
            peripheral.discoverCharacteristics([Self.ctrlUUID], for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard let chars = service.characteristics else { return }
        for ch in chars where ch.uuid == Self.ctrlUUID {
            ctrlChar = ch
            isConnected = true
            statusText = "ONLINE"
            startHeartbeat()
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didReadRSSI RSSI: NSNumber, error: Error?) {
        if error == nil {
            rssi = RSSI.intValue
        }
    }
}
