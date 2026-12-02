import Foundation
import RoutingPolicy
import XCTest

final class RoutingPolicyTests: XCTestCase {
    private let mac = Microphone(uid: "mac", kind: .builtIn)
    private let usb = Microphone(uid: "usb", kind: .wired)
    private let sony = Microphone(uid: "sony", kind: .bluetooth)
    private let aggregate = Microphone(uid: "aggregate", kind: .other)

    func testBuiltInProtectionRepairsBluetoothDefault() {
        var preferences = RoutingPreferences()
        preferences.mode = .builtIn
        XCTAssertEqual(RoutingPolicy.input(preferences: preferences, microphones: [sony, mac, usb],
                                          currentUID: sony.uid, inMeeting: false, suspended: false), .use(mac.uid))
    }

    func testUnknownAndBluetoothInputsAreNeverChosenForProtection() {
        var preferences = RoutingPreferences()
        preferences.mode = .selected
        preferences.preferredInputUID = sony.uid
        preferences.fallbackInputUID = aggregate.uid
        XCTAssertEqual(RoutingPolicy.input(preferences: preferences, microphones: [aggregate, sony],
                                          currentUID: sony.uid, inMeeting: false, suspended: false), .unavailable)
    }

    func testSelectedProtectionRequiresASavedPreference() {
        var preferences = RoutingPreferences()
        preferences.mode = .selected
        XCTAssertEqual(RoutingPolicy.input(preferences: preferences, microphones: [mac],
                                          currentUID: mac.uid, inMeeting: false, suspended: false), .needsPreference)
    }

    func testPreferencesRoundTrip() throws {
        var preferences = RoutingPreferences()
        preferences.mode = .external
        preferences.preferredInputUID = usb.uid
        preferences.fallbackInputUID = mac.uid
        preferences.meetingOutputUID = sony.uid
        preferences.fallbackOutputUID = "speaker"
        let data = try JSONEncoder().encode(preferences)
        XCTAssertEqual(try JSONDecoder().decode(RoutingPreferences.self, from: data), preferences)
    }

    func testFallbackAndReconnect() {
        var preferences = RoutingPreferences()
        preferences.mode = .external
        preferences.preferredInputUID = usb.uid
        preferences.fallbackInputUID = mac.uid
        XCTAssertEqual(RoutingPolicy.input(preferences: preferences, microphones: [mac],
                                          currentUID: mac.uid, inMeeting: false, suspended: false), .keep(mac.uid))
        XCTAssertEqual(RoutingPolicy.input(preferences: preferences, microphones: [mac, usb],
                                          currentUID: mac.uid, inMeeting: false, suspended: false), .use(usb.uid))
    }

    func testMeetingEnablesAutomaticProtectionUnlessPaused() {
        let preferences = RoutingPreferences()
        XCTAssertEqual(RoutingPolicy.input(preferences: preferences, microphones: [mac],
                                          currentUID: nil, inMeeting: false, suspended: false), .inactive)
        XCTAssertEqual(RoutingPolicy.input(preferences: preferences, microphones: [mac],
                                          currentUID: nil, inMeeting: true, suspended: false), .use(mac.uid))
        XCTAssertEqual(RoutingPolicy.input(preferences: preferences, microphones: [mac],
                                          currentUID: nil, inMeeting: true, suspended: true), .inactive)
    }

    func testMeetingOutputPrefersExistingDefaultOverFallback() {
        var preferences = RoutingPreferences()
        preferences.meetingOutputUID = "headset"
        preferences.fallbackOutputUID = "speaker"
        XCTAssertEqual(RoutingPolicy.meetingOutput(preferences: preferences, availableUIDs: ["speaker", "display"],
                                                   currentUID: "display"), "display")
        XCTAssertEqual(RoutingPolicy.meetingOutput(preferences: preferences, availableUIDs: ["speaker"],
                                                   currentUID: nil), "speaker")
        XCTAssertEqual(RoutingPolicy.meetingOutput(preferences: preferences, availableUIDs: ["headset", "speaker"],
                                                   currentUID: "speaker"), "headset")
    }

    func testDelayedWriteOnlyAwaitsAnUnconfirmedChangeFromTheOriginalRoute() {
        let available = Set([mac.uid, usb.uid, sony.uid])
        var change = RouteChange(beforeUID: mac.uid)
        change.record(appliedUID: usb.uid, replacing: mac.uid)
        XCTAssertTrue(change.awaitingConfirmation(currentUID: mac.uid, availableUIDs: available))
        XCTAssertFalse(change.awaitingConfirmation(currentUID: sony.uid, availableUIDs: available))
        change.observe(usb.uid)
        XCTAssertFalse(change.awaitingConfirmation(currentUID: mac.uid, availableUIDs: available))
    }

    func testRestorationRespectsExternalSelectionAndMissingDevices() {
        var change = RouteChange(beforeUID: mac.uid)
        XCTAssertNil(change.restoration(currentUID: usb.uid, availableUIDs: [mac.uid]))
        change.record(appliedUID: usb.uid, replacing: mac.uid)
        XCTAssertEqual(change.restoration(currentUID: usb.uid, availableUIDs: [mac.uid, usb.uid]), mac.uid)
        XCTAssertNil(change.restoration(currentUID: sony.uid, availableUIDs: [mac.uid, sony.uid]))
        XCTAssertNil(change.restoration(currentUID: usb.uid, availableUIDs: [usb.uid]))
    }
}
