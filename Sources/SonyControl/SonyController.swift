#if os(macOS)
import AppKit
import CoreBluetooth
import Observation

public enum SonyConnectionStatus: Equatable, Sendable {
    case idle
    case searching
    case disconnected
    case connecting
    case connected
    case unavailable(String)
}

/// One Sony control session. Audio routing remains independent of this controller.
@MainActor
@Observable
public final class SonyController {
    public private(set) var status: SonyConnectionStatus = .idle
    public private(set) var noise: SonyNoiseState?
    public private(set) var battery: SonyBattery?
    public private(set) var controlMessage: String?

    private enum Request {
        case initialize
        case battery
        case readNoise(UInt8)
        case setNoise(SonyCommand.NoiseReport, SonyNoiseMode, Int)

        var payload: [UInt8] {
            switch self {
            case .initialize: SonyCommand.initialize
            case .battery: SonyCommand.getBattery
            case .readNoise(let subtype): SonyCommand.getNoise(subtype: subtype)
            case .setNoise(let report, let mode, let level): report.setNoise(mode: mode, level: level)
            }
        }

        var changesNoise: Bool {
            if case .setNoise = self { return true }
            return false
        }
    }

    @ObservationIgnored private let monitor = SonyConnectionMonitor()
    @ObservationIgnored private var transport: SonyRFCOMM?
    @ObservationIgnored private var observers: [any NSObjectProtocol] = []
    @ObservationIgnored private var started = false
    @ObservationIgnored private var sleeping = false
    @ObservationIgnored private var retries = 0

    @ObservationIgnored private var decoder = SonyFrameDecoder()
    @ObservationIgnored private var sequence: UInt8 = 0
    @ObservationIgnored private var requests: [Request] = []
    @ObservationIgnored private var inFlight: Request?
    @ObservationIgnored private var isInitialized = false
    @ObservationIgnored private var lastNoiseReport: SonyCommand.NoiseReport?
    @ObservationIgnored private var expectedNoise: (mode: SonyNoiseMode, level: Int)?

    @ObservationIgnored private var sessionTimeout: Task<Void, Never>?
    @ObservationIgnored private var handshakeDelay: Task<Void, Never>?
    @ObservationIgnored private var ackTimeout: Task<Void, Never>?
    @ObservationIgnored private var reconnectDelay: Task<Void, Never>?
    @ObservationIgnored private var noiseTimeout: Task<Void, Never>?
    @ObservationIgnored private var levelDebounce: Task<Void, Never>?
    @ObservationIgnored private var confirmationTimeout: Task<Void, Never>?

    public init() {}

    public func start() {
        guard !started else { return }
        started = true
        monitor.onConnect = { [weak self] in
            guard let self, self.started, !self.sleeping, self.transport == nil else { return }
            self.retry()
        }
        monitor.start()

        let center = NSWorkspace.shared.notificationCenter
        observers = [
            center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.handleSleep() }
            },
            center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.handleWake() }
            }
        ]
        retry()
    }

    public func stop() {
        started = false
        sleeping = false
        monitor.stop()
        let center = NSWorkspace.shared.notificationCenter
        observers.forEach { center.removeObserver($0) }
        observers.removeAll()
        resetSession()
        status = .idle
    }

    public func retry() {
        guard started, !sleeping else { return }
        retries = 2
        openSession()
    }

    public func setMode(_ mode: SonyNoiseMode) {
        guard status == .connected, let report = lastNoiseReport else { return }
        levelDebounce?.cancel()
        requestNoiseChange(report, mode: mode, level: report.state.ambientLevel)
    }

    public func setAmbientLevel(_ level: Int) {
        guard status == .connected, noise?.mode == .ambient else { return }
        levelDebounce?.cancel()
        levelDebounce = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled, let self, let report = self.lastNoiseReport,
                  report.state.mode == .ambient else { return }
            self.requestNoiseChange(report, mode: .ambient, level: max(0, min(20, level)))
        }
    }

    private func handleSleep() {
        guard started else { return }
        sleeping = true
        resetSession()
        status = .idle
    }

    private func handleWake() {
        guard started else { return }
        sleeping = false
        retry()
    }

    private func openSession() {
        resetSession()
        status = .searching
        switch CBManager.authorization {
        case .denied, .restricted:
            status = .unavailable("Allow HeadphoneKit under Privacy & Security → Bluetooth, then retry.")
            return
        default:
            break
        }

        guard let device = SonyRFCOMM.connectedHeadphones() else {
            status = .disconnected
            return
        }

        let nextTransport = SonyRFCOMM()
        transport = nextTransport
        nextTransport.onEvent = { [weak self, weak nextTransport] event in
            guard let self, let nextTransport, self.transport === nextTransport else { return }
            self.handle(event)
        }
        status = .connecting
        sessionTimeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(8))
            guard !Task.isCancelled else { return }
            self?.fail("The WH-1000XM6 did not complete the Sony control handshake.")
        }
        nextTransport.open(for: device)
    }

    private func handle(_ event: SonyRFCOMM.Event) {
        switch event {
        case .open:
            handshakeDelay = Task { [weak self] in
                // The upstream implementation allows the audio/control link to settle.
                try? await Task.sleep(for: .milliseconds(500))
                guard !Task.isCancelled, let self else { return }
                self.requests.append(.initialize)
                self.sendNext()
            }
        case .closed:
            fail("The Sony control channel disconnected.")
        case .failed(let error):
            fail(error)
        case .received(let bytes):
            for frame in decoder.feed(bytes) {
                guard transport != nil else { return }
                handle(frame)
            }
        }
    }

    private func handle(_ frame: SonyFrame) {
        if frame.kind == .acknowledgement {
            guard let finished = inFlight, frame.sequence == (sequence ^ 1) else { return }
            sequence = frame.sequence
            inFlight = nil
            ackTimeout?.cancel()
            handleAcknowledgement(of: finished)
            sendNext()
            return
        }

        guard transmit(SonyFrame(kind: .acknowledgement, sequence: frame.sequence ^ 1, payload: [])),
              frame.kind == .command else { return }

        if frame.payload.first == 0x01, frame.payload.count == 8, status == .connecting {
            isInitialized = true
            prepareStateRequests()
        } else if status == .connected, let report = SonyCommand.decodeNoise(frame.payload) {
            publishNoise(report)
        } else if status == .connected, let battery = SonyCommand.decodeBattery(frame.payload) {
            self.battery = battery
        }
    }

    private func prepareStateRequests() {
        guard status == .connecting, isInitialized, inFlight == nil else { return }
        sessionTimeout?.cancel()
        status = .connected
        requests.append(.battery)
        requests.append(.readNoise(SonyCommand.xm6NoiseSubtype))
        sendNext()
    }

    private func handleAcknowledgement(of request: Request) {
        switch request {
        case .initialize:
            prepareStateRequests()
        case .setNoise(let report, _, _):
            // Acknowledgements confirm transport only. Ask the headset to read back its state.
            if !requests.contains(where: { $0.changesNoise }) {
                requests.insert(.readNoise(report.subtype), at: 0)
            }
        case .readNoise(let subtype):
            guard noise == nil else { return }
            scheduleNoiseFallback(after: subtype)
        case .battery:
            break
        }
    }

    private func scheduleNoiseFallback(after subtype: UInt8) {
        noiseTimeout?.cancel()
        noiseTimeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, let self, self.noise == nil else { return }
            if subtype == SonyCommand.xm6NoiseSubtype {
                self.requests.append(.readNoise(SonyCommand.legacyNoiseSubtype))
                self.sendNext()
            } else {
                self.controlMessage = "The headphones did not report a supported noise-control state."
            }
        }
    }

    private func requestNoiseChange(_ report: SonyCommand.NoiseReport, mode: SonyNoiseMode, level: Int) {
        requests.removeAll(where: { $0.changesNoise })
        requests.append(.setNoise(report, mode, level))
        sendNext()
    }

    private func publishNoise(_ report: SonyCommand.NoiseReport) {
        // Prefer the XM6-specific report if a legacy reply arrives after it.
        if lastNoiseReport?.subtype == SonyCommand.xm6NoiseSubtype,
           report.subtype != SonyCommand.xm6NoiseSubtype { return }
        lastNoiseReport = report
        noise = report.state
        noiseTimeout?.cancel()
        if let expectedNoise {
            if report.state.mode == expectedNoise.mode,
               expectedNoise.mode != .ambient || report.state.ambientLevel == expectedNoise.level {
                confirmationTimeout?.cancel()
                self.expectedNoise = nil
                controlMessage = nil
            }
        } else {
            controlMessage = nil
        }
    }

    private func sendNext() {
        guard transport != nil, inFlight == nil, !requests.isEmpty else { return }
        let request = requests.removeFirst()
        inFlight = request
        if case .setNoise(_, let mode, let level) = request {
            expectedNoise = (mode, level)
            controlMessage = "Waiting for the headphones to report the requested setting…"
            confirmationTimeout?.cancel()
            confirmationTimeout = Task { [weak self] in
                try? await Task.sleep(for: .seconds(5))
                guard !Task.isCancelled, let self else { return }
                self.expectedNoise = nil
                self.controlMessage = "The headphones did not confirm the requested setting."
            }
        }
        guard transmit(SonyFrame(kind: .command, sequence: sequence, payload: request.payload)) else { return }

        ackTimeout = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(2500))
            guard !Task.isCancelled else { return }
            // Reopen the session after timeout so a delayed ACK cannot advance a new request.
            self?.fail("The WH-1000XM6 stopped acknowledging Sony control commands.")
        }
    }

    private func transmit(_ frame: SonyFrame) -> Bool {
        guard transport?.send(frame.encode()) == true else {
            fail("The Sony control channel could not transmit a command.")
            return false
        }
        return true
    }

    private func fail(_ message: String) {
        resetSession()
        guard SonyRFCOMM.connectedHeadphones() != nil else {
            status = .disconnected
            return
        }
        status = .unavailable(message)
        guard started, !sleeping, retries > 0 else { return }
        let delay = retries == 2 ? 1 : 3
        retries -= 1
        reconnectDelay = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            self?.openSession()
        }
    }

    private func resetSession() {
        reconnectDelay?.cancel()
        sessionTimeout?.cancel()
        handshakeDelay?.cancel()
        ackTimeout?.cancel()
        noiseTimeout?.cancel()
        levelDebounce?.cancel()
        confirmationTimeout?.cancel()
        transport?.onEvent = nil
        transport?.close()
        transport = nil
        decoder = SonyFrameDecoder()
        sequence = 0
        requests.removeAll()
        inFlight = nil
        isInitialized = false
        lastNoiseReport = nil
        expectedNoise = nil
        noise = nil
        battery = nil
        controlMessage = nil
    }
}
#endif
