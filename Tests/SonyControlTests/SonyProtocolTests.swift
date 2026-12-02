import XCTest
@testable import SonyControl

final class SonyProtocolTests: XCTestCase {
    func testInitializationWireFrame() {
        let initFrame = SonyFrame(kind: .command, sequence: 0, payload: SonyCommand.initialize)
        let expected: [UInt8] = [0x3e, 0x0c, 0x00, 0x00, 0x00, 0x00, 0x02, 0x00, 0x00, 0x0e, 0x3c]
        XCTAssertEqual(initFrame.encode(), expected)

        var decoder = SonyFrameDecoder()
        XCTAssertEqual(decoder.feed([0xff] + Array(expected.prefix(5))), [])
        XCTAssertEqual(decoder.feed(Array(expected.dropFirst(5))), [initFrame])
    }

    func testStreamingDecoderWithEscapesAndConsecutiveFrames() {
        let command = SonyFrame(kind: .command, sequence: 1, payload: [0x3c, 0x3d, 0x3e])
        let acknowledgement = SonyFrame(kind: .acknowledgement, sequence: 0, payload: [])
        let wire = command.encode() + acknowledgement.encode()

        var decoder = SonyFrameDecoder()
        let matches = wire.flatMap { decoder.feed([$0]) }
        XCTAssertEqual(matches, [command, acknowledgement])
    }

    func testDecoderRejectsBadChecksumLengthAndEscape() {
        let good = SonyFrame(kind: .command, sequence: 0, payload: SonyCommand.getBattery)
        var badChecksum = good.encode()
        badChecksum[badChecksum.count - 2] = 0x00
        let badLength: [UInt8] = [0x3e, 0x0c, 0, 0, 0, 0, 2, 0x0e, 0x3c]
        let badEscape: [UInt8] = [0x3e, 0x3d, 0xff, 0x3c]

        var decoder = SonyFrameDecoder()
        XCTAssertEqual(decoder.feed(badChecksum + badLength + badEscape + good.encode()), [good])
    }

    func testOversizedOrTruncatedFrameDoesNotHideNextValidFrame() {
        let next = SonyFrame(kind: .acknowledgement, sequence: 1, payload: [])
        var decoder = SonyFrameDecoder()
        XCTAssertEqual(decoder.feed([0x3e] + Array(repeating: 0x00, count: 9000)), [])
        XCTAssertFalse(decoder.isInsideFrame)
        XCTAssertEqual(decoder.feed([0x3e, 0x0c] + next.encode()), [next])
    }

    func testXM6Firmware315NoiseCapturesAndWriteSubtype() throws {
        // Published WH-1000XM6 firmware 3.1.5 payloads from sony-device-center #74.
        let ambient = try XCTUnwrap(SonyCommand.decodeNoise([0x67, 0x19, 1, 1, 1, 0, 10, 0, 0]))
        XCTAssertEqual(ambient.state.mode, .ambient)
        XCTAssertEqual(ambient.state.ambientLevel, 10)
        XCTAssertEqual(ambient.setNoise(mode: .anc, level: 10), [0x68, 0x17, 1, 1, 0, 0, 10])

        let button = try XCTUnwrap(SonyCommand.decodeNoise([0x69, 0x19, 1, 1, 0, 0, 3, 0, 0]))
        XCTAssertEqual(button.state.mode, .anc)
        XCTAssertEqual(button.state.ambientLevel, 3)

        XCTAssertNil(SonyCommand.decodeNoise([0x67, 0x17, 0, 0, 0, 0, 0]))
    }

    func testLegacyNoiseReportAndUnrecognizedNoiseVariants() throws {
        let legacy = try XCTUnwrap(SonyCommand.decodeNoise([0x67, 0x15, 1, 0, 0, 1, 10]))
        XCTAssertEqual(legacy.state.mode, .off)
        XCTAssertTrue(legacy.state.focusOnVoice)
        XCTAssertEqual(legacy.setNoise(mode: .ambient, level: 22), [0x68, 0x15, 1, 1, 1, 1, 20])

        XCTAssertNil(SonyCommand.decodeNoise([0x67, 0x19, 1, 1, 1, 0, 10]))
        XCTAssertNil(SonyCommand.decodeNoise([0x69, 0x15, 1, 1, 1, 0, 99]))
        XCTAssertNil(SonyCommand.decodeNoise([0x69, 0x17, 1, 1, 1, 3, 0, 10]))
    }

    func testSingleBatteryReportAndNotification() {
        XCTAssertEqual(SonyCommand.decodeBattery([0x23, 0, 85, 0]), SonyBattery(percent: 85, charging: false))
        XCTAssertEqual(SonyCommand.decodeBattery([0x25, 0, 100, 1]), SonyBattery(percent: 100, charging: true))
        XCTAssertNil(SonyCommand.decodeBattery([0x25, 0, 101, 1]))
        XCTAssertNil(SonyCommand.decodeBattery([0x25, 1, 90, 1]))
        XCTAssertNil(SonyCommand.decodeBattery([0x23, 0, 90]))
    }
}
