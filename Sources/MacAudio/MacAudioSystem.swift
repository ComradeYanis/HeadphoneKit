import CoreAudio
import CoreFoundation
import Foundation

public enum MacAudioTransport: String, Sendable {
    case builtIn = "Built-in"
    case bluetooth = "Bluetooth"
    case bluetoothLE = "Bluetooth LE"
    case usb = "USB"
    case thunderbolt = "Thunderbolt"
    case hdmi = "HDMI"
    case displayPort = "DisplayPort"
    case airPlay = "AirPlay"
    case virtual = "Virtual"
    case aggregate = "Aggregate"
    case other = "Other"

    public var isBluetooth: Bool {
        self == .bluetooth || self == .bluetoothLE
    }

    init(_ value: UInt32?) {
        guard let value else {
            self = .other
            return
        }
        switch value {
        case kAudioDeviceTransportTypeBuiltIn: self = .builtIn
        case kAudioDeviceTransportTypeBluetooth: self = .bluetooth
        case kAudioDeviceTransportTypeBluetoothLE: self = .bluetoothLE
        case kAudioDeviceTransportTypeUSB: self = .usb
        case kAudioDeviceTransportTypeThunderbolt: self = .thunderbolt
        case kAudioDeviceTransportTypeHDMI: self = .hdmi
        case kAudioDeviceTransportTypeDisplayPort: self = .displayPort
        case kAudioDeviceTransportTypeAirPlay: self = .airPlay
        case kAudioDeviceTransportTypeVirtual: self = .virtual
        case kAudioDeviceTransportTypeAggregate: self = .aggregate
        default: self = .other
        }
    }
}

public struct MacAudioDevice: Identifiable, Equatable, Sendable {
    public let uid: String
    public let name: String
    public let transport: MacAudioTransport
    public let inputChannels: Int
    public let outputChannels: Int
    public let canSetDefaultInput: Bool
    public let canSetDefaultOutput: Bool
    public let nominalSampleRate: Double?
    public let inputFormat: String?
    public let outputFormat: String?

    public var id: String { uid }
}

public struct MacAudioSnapshot: Equatable, Sendable {
    public let devices: [MacAudioDevice]
    public let defaultInputUID: String?
    public let defaultOutputUID: String?
}

public enum MacAudioError: LocalizedError {
    case hal(operation: String, property: UInt32, status: Int32)
    case malformedProperty(UInt32)
    case deviceUnavailable
    case unsupportedDefault(input: Bool)

    public var errorDescription: String? {
        switch self {
        case let .hal(operation, property, status):
            return "Core Audio could not \(operation) \(fourCC(property)) (OSStatus \(status))."
        case let .malformedProperty(property):
            return "Core Audio returned invalid data for \(fourCC(property))."
        case .deviceUnavailable:
            return "The selected audio device is no longer available."
        case .unsupportedDefault(let input):
            return "The selected device cannot be the default \(input ? "input" : "output")."
        }
    }
}

@MainActor
public final class MacAudioSystem {
    private var listeners: PropertyListeners?
    private var onChange: (@MainActor () -> Void)?
    private var observationID: UUID?
    private var notificationPending = false

    public init() {}

    public func snapshot() throws -> MacAudioSnapshot {
        let inputID = try HAL.defaultDevice(.input)
        let outputID = try HAL.defaultDevice(.output)
        let devices = try HAL.deviceIDs().compactMap(HAL.device).sorted {
            let order = $0.name.localizedStandardCompare($1.name)
            return order == .orderedSame ? $0.uid < $1.uid : order == .orderedAscending
        }
        return MacAudioSnapshot(
            devices: devices,
            defaultInputUID: inputID.flatMap(HAL.uid),
            defaultOutputUID: outputID.flatMap(HAL.uid)
        )
    }

    public func setDefaultInput(uid: String) throws {
        try HAL.setDefault(uid: uid, direction: .input)
    }

    public func setDefaultOutput(uid: String) throws {
        try HAL.setDefault(uid: uid, direction: .output)
    }

    public func observe(onChange: @escaping @MainActor () -> Void) throws {
        stopObserving()
        let id = UUID()
        let newListeners = PropertyListeners { [weak self] _, _ in
            Task { @MainActor [weak self] in
                self?.scheduleNotification(for: id)
            }
        }
        for property in HAL.systemProperties {
            try newListeners.add(property)
        }
        listeners = newListeners
        observationID = id
        self.onChange = onChange
        updateDeviceListeners()
    }

    public func stopObserving() {
        listeners = nil
        onChange = nil
        observationID = nil
        notificationPending = false
    }

    private func scheduleNotification(for id: UUID) {
        guard observationID == id, !notificationPending else { return }
        notificationPending = true
        Task { @MainActor [weak self] in
            guard let self, self.observationID == id else { return }
            self.notificationPending = false
            self.updateDeviceListeners()
            self.onChange?()
        }
    }

    private func updateDeviceListeners() {
        // During a topology change the device list may briefly be unreadable.
        // Keep existing registrations in that case and retry at the next event.
        guard let devices = try? HAL.deviceIDs() else { return }
        let desired = Set(HAL.systemProperties + devices.flatMap(HAL.deviceProperties))
        listeners?.reconcile(with: desired)
    }
}

private enum Direction: CaseIterable {
    case input, output

    var scope: AudioObjectPropertyScope {
        self == .input ? kAudioObjectPropertyScopeInput : kAudioObjectPropertyScopeOutput
    }

    var defaultSelector: AudioObjectPropertySelector {
        self == .input ? kAudioHardwarePropertyDefaultInputDevice : kAudioHardwarePropertyDefaultOutputDevice
    }
}

private struct Property: Hashable {
    let object: AudioObjectID
    let selector: AudioObjectPropertySelector
    var scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal

    var address: AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: scope,
            mElement: kAudioObjectPropertyElementMain
        )
    }

    var exists: Bool {
        var address = address
        return AudioObjectHasProperty(object, &address)
    }

    func check(_ status: OSStatus, operation: String) throws {
        guard status == kAudioHardwareNoError else {
            throw MacAudioError.hal(operation: operation, property: selector, status: status)
        }
    }

    func size() throws -> UInt32 {
        var address = address
        var size: UInt32 = 0
        try check(AudioObjectGetPropertyDataSize(object, &address, 0, nil, &size), operation: "size")
        return size
    }

    func read(into pointer: UnsafeMutableRawPointer, size: inout UInt32) throws {
        var address = address
        try check(AudioObjectGetPropertyData(object, &address, 0, nil, &size, pointer), operation: "read")
    }

    func read<Value>(_ initial: Value) throws -> Value {
        var value = initial
        let expected = UInt32(MemoryLayout<Value>.size)
        var size = expected
        try withUnsafeMutablePointer(to: &value) { pointer in
            try read(into: pointer, size: &size)
        }
        guard size == expected else { throw MacAudioError.malformedProperty(selector) }
        return value
    }

    func readString() throws -> String? {
        // HAL transfers ownership of these CFString properties to the caller.
        try read(nil as Unmanaged<CFString>?).map { $0.takeRetainedValue() as String }
    }

    func readIDs() throws -> [AudioObjectID] {
        var byteCount = try size()
        let stride = UInt32(MemoryLayout<AudioObjectID>.stride)
        guard byteCount.isMultiple(of: stride) else { throw MacAudioError.malformedProperty(selector) }
        guard byteCount > 0 else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(byteCount / stride))
        try ids.withUnsafeMutableBytes { buffer in
            guard let base = buffer.baseAddress else { throw MacAudioError.malformedProperty(selector) }
            try read(into: base, size: &byteCount)
        }
        guard byteCount.isMultiple(of: stride), Int(byteCount / stride) <= ids.count else {
            throw MacAudioError.malformedProperty(selector)
        }
        return Array(ids.prefix(Int(byteCount / stride)))
    }

    func writeID(_ id: AudioObjectID) throws {
        var address = address
        var isSettable: DarwinBoolean = false
        try check(AudioObjectIsPropertySettable(object, &address, &isSettable), operation: "check")
        guard isSettable.boolValue else {
            throw MacAudioError.unsupportedDefault(input: selector == kAudioHardwarePropertyDefaultInputDevice)
        }
        var value = id
        let size = UInt32(MemoryLayout<AudioObjectID>.size)
        try check(AudioObjectSetPropertyData(object, &address, 0, nil, size, &value), operation: "set")
    }
}

private enum HAL {
    private static let system = AudioObjectID(kAudioObjectSystemObject)
    private static let deviceList = Property(object: system, selector: kAudioHardwarePropertyDevices)
    private static let unknown = AudioObjectID(kAudioObjectUnknown)

    static let systemProperties = [deviceList] + Direction.allCases.map(defaultProperty)

    static func deviceIDs() throws -> [AudioObjectID] {
        try deviceList.readIDs().filter { $0 != unknown }
    }

    static func defaultDevice(_ direction: Direction) throws -> AudioObjectID? {
        let id = try defaultProperty(direction).read(unknown)
        return id == unknown ? nil : id
    }

    private static func defaultProperty(_ direction: Direction) -> Property {
        Property(object: system, selector: direction.defaultSelector)
    }

    static func uid(_ id: AudioObjectID) -> String? {
        try? Property(object: id, selector: kAudioDevicePropertyDeviceUID).readString()
    }

    static func device(_ id: AudioObjectID) -> MacAudioDevice? {
        // A device can disappear between the list read and an individual property read.
        guard let uid = uid(id), !uid.isEmpty,
              let name = try? Property(object: id, selector: kAudioObjectPropertyName).readString() else {
            return nil
        }
        let inputChannels = channels(id, .input)
        let outputChannels = channels(id, .output)
        guard inputChannels > 0 || outputChannels > 0 else { return nil }
        let transport = try? Property(object: id, selector: kAudioDevicePropertyTransportType).read(UInt32(0))
        let rate = try? Property(object: id, selector: kAudioDevicePropertyNominalSampleRate).read(Float64(0))
        return MacAudioDevice(
            uid: uid,
            name: name,
            transport: MacAudioTransport(transport),
            inputChannels: inputChannels,
            outputChannels: outputChannels,
            canSetDefaultInput: inputChannels > 0 && canBeDefault(id, .input),
            canSetDefaultOutput: outputChannels > 0 && canBeDefault(id, .output),
            nominalSampleRate: rate.flatMap { $0.isFinite && $0 > 0 ? $0 : nil },
            inputFormat: inputChannels > 0 ? formats(id, .input) : nil,
            outputFormat: outputChannels > 0 ? formats(id, .output) : nil
        )
    }

    static func setDefault(uid target: String, direction: Direction) throws {
        // Resolve the stable UID afresh so a disconnected device's HAL ID is never persisted.
        guard let id = try deviceIDs().first(where: { uid($0) == target }) else {
            throw MacAudioError.deviceUnavailable
        }
        guard try defaultDevice(direction) != id else { return }
        guard channels(id, direction) > 0, canBeDefault(id, direction) else {
            throw MacAudioError.unsupportedDefault(input: direction == .input)
        }
        guard uid(id) == target else { throw MacAudioError.deviceUnavailable }
        try defaultProperty(direction).writeID(id)
    }

    static func deviceProperties(_ id: AudioObjectID) -> [Property] {
        var properties = [Property(object: id, selector: kAudioDevicePropertyNominalSampleRate)]
        for direction in Direction.allCases {
            properties += [
                scoped(id, kAudioDevicePropertyStreamConfiguration, direction),
                scoped(id, kAudioDevicePropertyStreams, direction),
                scoped(id, kAudioDevicePropertyDeviceCanBeDefaultDevice, direction)
            ]
            properties += streams(id, direction).map { Property(object: $0, selector: kAudioStreamPropertyVirtualFormat) }
        }
        return properties.filter(\.exists)
    }

    private static func scoped(
        _ id: AudioObjectID, _ selector: AudioObjectPropertySelector, _ direction: Direction
    ) -> Property {
        Property(object: id, selector: selector, scope: direction.scope)
    }

    private static func streams(_ id: AudioObjectID, _ direction: Direction) -> [AudioObjectID] {
        (try? scoped(id, kAudioDevicePropertyStreams, direction).readIDs()) ?? []
    }

    private static func canBeDefault(_ id: AudioObjectID, _ direction: Direction) -> Bool {
        let property = scoped(id, kAudioDevicePropertyDeviceCanBeDefaultDevice, direction)
        // The system default setter is authoritative when a driver omits this optional hint.
        return (try? property.read(UInt32(0))).map { $0 != 0 } ?? true
    }

    private static func channels(_ id: AudioObjectID, _ direction: Direction) -> Int {
        let property = scoped(id, kAudioDevicePropertyStreamConfiguration, direction)
        let minimumHeader = UInt32(MemoryLayout<UInt32>.size)
        guard var size = try? property.size(), size >= minimumHeader else { return 0 }
        let allocationSize = max(Int(size), MemoryLayout<AudioBufferList>.size)
        let raw = UnsafeMutableRawPointer.allocate(
            byteCount: allocationSize,
            alignment: MemoryLayout<AudioBufferList>.alignment
        )
        defer { raw.deallocate() }
        guard (try? property.read(into: raw, size: &size)) != nil,
              Int(size) <= allocationSize,
              size >= minimumHeader else { return 0 }
        // AudioBufferList ends with a variable-length array of AudioBuffer records.
        let headerSize = MemoryLayout<AudioBufferList>.size - MemoryLayout<AudioBuffer>.size
        let bufferCount = Int(raw.load(as: UInt32.self))
        guard bufferCount > 0, Int(size) >= headerSize,
              bufferCount <= (Int(size) - headerSize) / MemoryLayout<AudioBuffer>.stride else { return 0 }
        let list = raw.bindMemory(to: AudioBufferList.self, capacity: 1)
        return UnsafeMutableAudioBufferListPointer(list).reduce(0) { $0 + Int($1.mNumberChannels) }
    }

    private static func formats(_ id: AudioObjectID, _ direction: Direction) -> String? {
        let descriptions: [String] = streams(id, direction).compactMap { stream in
            let property = Property(object: stream, selector: kAudioStreamPropertyVirtualFormat)
            guard let format = try? property.read(AudioStreamBasicDescription()) else { return nil }
            let sampleRate = format.mSampleRate
            let rate = sampleRate.isFinite && sampleRate > 0
                ? sampleRate.formatted(.number.precision(.fractionLength(0...2))) + " Hz"
                : "unknown rate"
            let fields = [fourCC(format.mFormatID), rate, "\(format.mChannelsPerFrame) ch"]
            let bits = format.mBitsPerChannel
            return (bits > 0 ? fields + ["\(bits)-bit"] : fields).joined(separator: " · ")
        }
        return descriptions.isEmpty ? nil : descriptions.joined(separator: " / ")
    }
}

private final class PropertyListeners {
    private let queue = DispatchQueue.main
    private let callback: AudioObjectPropertyListenerBlock
    private var installed: Set<Property> = []

    init(callback: @escaping AudioObjectPropertyListenerBlock) {
        self.callback = callback
    }

    deinit {
        for property in installed {
            remove(property)
        }
    }

    func add(_ property: Property) throws {
        guard !installed.contains(property) else { return }
        var address = property.address
        let status = AudioObjectAddPropertyListenerBlock(property.object, &address, queue, callback)
        try property.check(status, operation: "observe")
        installed.insert(property)
    }

    func reconcile(with desired: Set<Property>) {
        for property in installed.subtracting(desired) {
            remove(property)
            installed.remove(property)
        }
        for property in desired.subtracting(installed) {
            // Per-device optional properties can disappear before registration.
            try? add(property)
        }
    }

    private func remove(_ property: Property) {
        var address = property.address
        _ = AudioObjectRemovePropertyListenerBlock(property.object, &address, queue, callback)
    }
}

private func fourCC(_ value: UInt32) -> String {
    let bytes = [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: value >> $0) }
    return bytes.allSatisfy { (32...126).contains($0) }
        ? String(decoding: bytes, as: UTF8.self)
        : String(format: "0x%08X", value)
}
