// Sony MDR wire layouts adapted from XM6 Control and SonyBridge (MIT).
// See docs/research/licenses/ for upstream notices.

public enum SonyNoiseMode: String, CaseIterable, Equatable, Sendable {
    case anc
    case ambient
    case off
}

public struct SonyNoiseState: Equatable, Sendable {
    public let mode: SonyNoiseMode
    public let ambientLevel: Int
    public let focusOnVoice: Bool
}

public struct SonyBattery: Equatable, Sendable {
    public let percent: Int
    public let charging: Bool
}

struct SonyFrame: Equatable {
    enum Kind: UInt8 {
        case acknowledgement = 0x01
        case command = 0x0c
        case secondaryCommand = 0x0e
    }

    static let start: UInt8 = 0x3e
    static let end: UInt8 = 0x3c
    static let escape: UInt8 = 0x3d

    let kind: Kind
    let sequence: UInt8
    let payload: [UInt8]

    func encode() -> [UInt8] {
        let length = UInt32(payload.count)
        var body = [kind.rawValue, sequence]
        for shift in [24, 16, 8, 0] {
            body.append(UInt8(truncatingIfNeeded: length >> shift))
        }
        body.append(contentsOf: payload)
        body.append(body.reduce(0, &+))

        var wire = [Self.start]
        for byte in body {
            if byte == Self.start || byte == Self.end || byte == Self.escape {
                wire.append(Self.escape)
                wire.append(byte & 0xef)
            } else {
                wire.append(byte)
            }
        }
        wire.append(Self.end)
        return wire
    }

    static func decode(body: [UInt8]) -> SonyFrame? {
        guard body.count >= 7, let checksum = body.last,
              let kind = Kind(rawValue: body[0]),
              body[1] <= 1,
              body.dropLast().reduce(0, &+) == checksum else { return nil }
        let length = body[2...5].reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
        guard Int(length) == body.count - 7,
              (length == 0) == (kind == .acknowledgement) else { return nil }
        return SonyFrame(kind: kind, sequence: body[1], payload: Array(body[6..<(body.count - 1)]))
    }
}

struct SonyFrameDecoder {
    private(set) var isInsideFrame = false
    private var isEscaped = false
    private var body: [UInt8] = []
    private static let maximumBodySize = 8192

    mutating func feed(_ chunk: [UInt8]) -> [SonyFrame] {
        var frames: [SonyFrame] = []
        for byte in chunk {
            // Literal markers cannot occur inside a well-formed escaped body.
            if byte == SonyFrame.start {
                reset()
                isInsideFrame = true
            } else if isInsideFrame {
                switch (isEscaped, byte) {
                case (false, SonyFrame.end):
                    if let frame = SonyFrame.decode(body: body) {
                        frames.append(frame)
                    }
                    reset()
                case (false, SonyFrame.escape):
                    isEscaped = true
                case (true, 0x2c...0x2e):
                    body.append(byte | 0x10)
                    isEscaped = false
                case (true, _):
                    reset()
                default:
                    body.append(byte)
                }

                if body.count > Self.maximumBodySize { reset() }
            }
        }
        return frames
    }

    private mutating func reset() {
        isInsideFrame = false
        isEscaped = false
        body.removeAll(keepingCapacity: true)
    }
}

enum SonyCommand {
    static let initialize: [UInt8] = [0x00, 0x00]
    static let getBattery: [UInt8] = [0x22, 0x00]
    static let xm6NoiseSubtype: UInt8 = 0x19
    static let legacyNoiseSubtype: UInt8 = 0x15

    static func getNoise(subtype: UInt8) -> [UInt8] { [0x66, subtype] }

    struct NoiseReport {
        let state: SonyNoiseState
        let subtype: UInt8
        let hasWindByte: Bool

        func setNoise(mode: SonyNoiseMode, level: Int) -> [UInt8] {
            // Firmware 3.1.5 reports 0x19 state and accepts the 0x17 write.
            let writeSubtype: UInt8 = subtype == SonyCommand.xm6NoiseSubtype ? 0x17 : subtype
            var payload: [UInt8] = [0x68, writeSubtype, 0x01, mode == .off ? 0x00 : 0x01, mode == .ambient ? 0x01 : 0x00]
            if hasWindByte { payload.append(0x02) }
            payload.append(state.focusOnVoice ? 0x01 : 0x00)
            payload.append(UInt8(max(0, min(20, level))))
            return payload
        }
    }

    static func decodeNoise(_ payload: [UInt8]) -> NoiseReport? {
        guard (7...9).contains(payload.count), [0x67, 0x69].contains(payload[0]),
              payload[2] == 0x01,
              payload[3] <= 1, payload[4] <= 1 else { return nil }

        let subtype = payload[1]
        let focusIndex: Int
        switch (subtype, payload.count) {
        case (xm6NoiseSubtype, 9), (legacyNoiseSubtype, 7), (0x17, 7):
            focusIndex = 5
        case (0x17, 8) where payload[5] == 0x02:
            focusIndex = 6
        default:
            return nil
        }
        let focus = payload[focusIndex]
        let level = payload[focusIndex + 1]
        guard focus <= 1, level <= 20 else { return nil }

        let mode: SonyNoiseMode
        if payload[3] == 0 {
            mode = .off
        } else {
            mode = payload[4] == 1 ? .ambient : .anc
        }
        return NoiseReport(state: SonyNoiseState(mode: mode, ambientLevel: Int(level), focusOnVoice: focus == 1),
                           subtype: subtype, hasWindByte: focusIndex == 6)
    }

    static func decodeBattery(_ payload: [UInt8]) -> SonyBattery? {
        guard payload.count == 4, [0x23, 0x25].contains(payload[0]),
              payload[1] == 0, payload[2] <= 100, payload[3] <= 1 else { return nil }
        return SonyBattery(percent: Int(payload[2]), charging: payload[3] == 1)
    }
}
