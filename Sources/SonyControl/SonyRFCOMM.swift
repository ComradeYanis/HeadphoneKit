#if os(macOS)
import Foundation
import IOBluetooth

@MainActor
final class SonyConnectionMonitor: NSObject {
    var onConnect: (() -> Void)?
    private var notification: IOBluetoothUserNotification?

    func start() {
        guard notification == nil else { return }
        notification = IOBluetoothDevice.register(forConnectNotifications: self,
                                                  selector: #selector(deviceConnected(_:device:)))
    }

    func stop() {
        notification?.unregister()
        notification = nil
    }

    @objc nonisolated private func deviceConnected(_ notification: IOBluetoothUserNotification,
                                                   device: IOBluetoothDevice) {
        DispatchQueue.main.async { [weak self] in
            self?.onConnect?()
        }
    }
}

@MainActor
final class SonyRFCOMM: NSObject {
    enum Event {
        case open
        case closed
        case received([UInt8])
        case failed(String)
    }

    private static let services = [
        "956C7B26-D49A-4BA8-B03F-B17D393CB6E2",
        "96CC203E-5068-46AD-B32D-E316F5E069BA"
    ]

    var onEvent: ((Event) -> Void)?
    private var device: IOBluetoothDevice?
    private var channel: IOBluetoothRFCOMMChannel?
    private var nextWriteID: UInt = 1
    private var writes: [UInt: NSData] = [:]

    static func connectedHeadphones() -> IOBluetoothDevice? {
        let paired = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] ?? []
        return paired.first { device in
            device.isConnected() && (device.name ?? "").localizedCaseInsensitiveContains("WH-1000XM6")
        }
    }

    func open(for device: IOBluetoothDevice) {
        self.device = device
        if let channelID = Self.controlChannelID(on: device) {
            openChannel(on: device, id: channelID)
            return
        }

        let code = device.performSDPQuery(self)
        if code != kIOReturnSuccess {
            onEvent?(.failed("Sony service discovery could not start (Bluetooth error \(code))."))
        }
    }

    func close() {
        if let channel {
            _ = channel.setDelegate(nil)
            _ = channel.close()
        }
        channel = nil
        device = nil
        writes.removeAll()
    }

    func send(_ bytes: [UInt8]) -> Bool {
        guard let channel, !bytes.isEmpty, bytes.count <= Int(channel.getMTU()),
              writes.count < 64 else { return false }

        // Retain each submitted buffer until its delegate callback or channel close.
        let storage = bytes.withUnsafeBytes { NSData(bytes: $0.baseAddress, length: $0.count) }
        let writeID = nextWriteID
        nextWriteID += 1
        writes[writeID] = storage
        let code = channel.writeAsync(UnsafeMutableRawPointer(mutating: storage.bytes),
                                      length: UInt16(bytes.count),
                                      refcon: UnsafeMutableRawPointer(bitPattern: writeID))
        if code != kIOReturnSuccess { writes.removeValue(forKey: writeID) }
        return code == kIOReturnSuccess
    }

    private static func controlChannelID(on device: IOBluetoothDevice) -> BluetoothRFCOMMChannelID? {
        for service in services {
            guard var bytes = UUID(uuidString: service)?.uuid else { continue }
            let uuid = withUnsafeBytes(of: &bytes) { raw in
                IOBluetoothSDPUUID(bytes: raw.baseAddress, length: raw.count)
            }
            guard let uuid, let record = device.getServiceRecord(for: uuid) else { continue }

            var channelID: BluetoothRFCOMMChannelID = 0
            if record.getRFCOMMChannelID(&channelID) == kIOReturnSuccess, channelID > 0 {
                return channelID
            }
        }
        return nil
    }

    private func openChannel(on device: IOBluetoothDevice, id: BluetoothRFCOMMChannelID) {
        var newChannel: IOBluetoothRFCOMMChannel?
        let code = device.openRFCOMMChannelAsync(&newChannel, withChannelID: id, delegate: self)
        guard code == kIOReturnSuccess, let newChannel else {
            onEvent?(.failed("Sony control channel could not open (Bluetooth error \(code))."))
            return
        }
        channel = newChannel
    }

    // IOBluetoothDevice invokes this informal delegate by Objective-C selector.
    @objc nonisolated func sdpQueryComplete(_ completedDevice: IOBluetoothDevice!, status: IOReturn) {
        guard let completedDevice else { return }
        let deviceID = ObjectIdentifier(completedDevice)
        DispatchQueue.main.async { [weak self] in
            guard let self, let device = self.device, ObjectIdentifier(device) == deviceID else { return }
            guard status == kIOReturnSuccess,
                  let channelID = Self.controlChannelID(on: device) else {
                self.onEvent?(.failed("The Sony control service is unavailable. Reconnect the headphones and check Bluetooth permission."))
                return
            }
            self.openChannel(on: device, id: channelID)
        }
    }

    private func ownsChannel(_ id: ObjectIdentifier) -> Bool {
        channel.map { ObjectIdentifier($0) == id } ?? false
    }
}

extension SonyRFCOMM: IOBluetoothRFCOMMChannelDelegate {
    nonisolated func rfcommChannelOpenComplete(_ rfcommChannel: IOBluetoothRFCOMMChannel!, status error: IOReturn) {
        guard let rfcommChannel else { return }
        let id = ObjectIdentifier(rfcommChannel)
        DispatchQueue.main.async { [weak self] in
            guard let self, self.ownsChannel(id) else { return }
            if error == kIOReturnSuccess {
                self.onEvent?(.open)
            } else {
                self.onEvent?(.failed("Sony control channel failed to open (Bluetooth error \(error))."))
            }
        }
    }

    nonisolated func rfcommChannelData(_ rfcommChannel: IOBluetoothRFCOMMChannel!,
                                      data dataPointer: UnsafeMutableRawPointer!, length dataLength: Int) {
        guard let rfcommChannel, let dataPointer, (1...Int(UInt16.max)).contains(dataLength) else { return }
        let id = ObjectIdentifier(rfcommChannel)
        let bytes = Array(UnsafeRawBufferPointer(start: dataPointer, count: dataLength))
        DispatchQueue.main.async { [weak self] in
            guard let self, self.ownsChannel(id) else { return }
            self.onEvent?(.received(bytes))
        }
    }

    nonisolated func rfcommChannelWriteComplete(_ rfcommChannel: IOBluetoothRFCOMMChannel!,
                                               refcon: UnsafeMutableRawPointer!, status error: IOReturn) {
        guard let rfcommChannel, let refcon else { return }
        let id = ObjectIdentifier(rfcommChannel)
        let writeID = UInt(bitPattern: refcon)
        DispatchQueue.main.async { [weak self] in
            guard let self, self.ownsChannel(id) else { return }
            self.writes.removeValue(forKey: writeID)
            if error != kIOReturnSuccess {
                self.onEvent?(.failed("Sony control transmission failed (Bluetooth error \(error))."))
            }
        }
    }

    nonisolated func rfcommChannelClosed(_ rfcommChannel: IOBluetoothRFCOMMChannel!) {
        guard let rfcommChannel else { return }
        let id = ObjectIdentifier(rfcommChannel)
        DispatchQueue.main.async { [weak self] in
            guard let self, self.ownsChannel(id) else { return }
            self.channel = nil
            self.writes.removeAll()
            self.onEvent?(.closed)
        }
    }
}
#endif
