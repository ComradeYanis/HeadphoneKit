import Foundation
import MacAudio
import Observation
import RoutingPolicy

@MainActor @Observable
final class AudioModel {
    private let audio = MacAudioSystem()
    private let defaults = UserDefaults.standard
    private static let preferencesKey = "routingPreferences.v1"
    private var pendingRefresh: Task<Void, Never>?
    private var meeting: Meeting?
    private var pendingRollback: Meeting?
    private var rollbackDeadline: Task<Void, Never>?
    private var lastInputRequest: InputRequest?
    private var inputConfirmation: Task<Void, Never>?
    private(set) var snapshot: MacAudioSnapshot?
    private(set) var lastChange: Date?
    private(set) var protectionStatus = "Off"
    private(set) var routingError: String?
    private(set) var observerError: String?
    private(set) var isPaused = false

    var preferences: RoutingPreferences {
        didSet {
            if let data = try? JSONEncoder().encode(preferences) {
                defaults.set(data, forKey: Self.preferencesKey)
            }
            if oldValue.mode != preferences.mode {
                isPaused = false
            }
            refresh()
        }
    }

    var inMeeting: Bool { meeting != nil }
    var isRestoring: Bool { pendingRollback != nil }
    var inputs: [MacAudioDevice] { snapshot?.devices.filter { $0.inputChannels > 0 } ?? [] }
    var outputs: [MacAudioDevice] { snapshot?.devices.filter { $0.outputChannels > 0 } ?? [] }
    var separateInputs: [MacAudioDevice] { inputs.filter { $0.canSetDefaultInput && microphone($0).isVerifiedSeparate } }

    private struct InputRequest {
        let observedUID: String?
        let targetUID: String
        let time: Date
    }

    private struct Meeting {
        var input: RouteChange
        var output: RouteChange
        let priorPause: Bool
    }

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.preferencesKey),
           let saved = try? JSONDecoder().decode(RoutingPreferences.self, from: data) {
            preferences = saved
        } else {
            preferences = RoutingPreferences()
        }
    }

    func start() {
        do {
            try audio.observe { [weak self] in self?.scheduleRefresh() }
            observerError = nil
        } catch {
            observerError = "Audio changes may require a manual refresh. \(error.localizedDescription)"
        }
        refresh()
    }

    func stop() {
        pendingRefresh?.cancel()
        pendingRefresh = nil
        inputConfirmation?.cancel()
        inputConfirmation = nil
        rollbackDeadline?.cancel()
        rollbackDeadline = nil
        audio.stopObserving()
    }

    private func scheduleRefresh() {
        // Coalesce a burst within one interval, even if audio events continue arriving.
        guard pendingRefresh == nil else { return }
        pendingRefresh = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(180))
            guard !Task.isCancelled, let self else { return }
            self.pendingRefresh = nil
            self.reconcile()
        }
    }

    func refresh() {
        lastInputRequest = nil
        routingError = nil
        reconcile()
    }

    private func reconcile() {
        perform(clearOnSuccess: false) {
            let current = try audio.snapshot()
            updateSnapshot(current)
            if isRestoring {
                try processRollback(current, allowWaiting: true)
                return
            }
            try enforceInput(current)
        }
    }

    func selectInput(_ uid: String) {
        perform {
            try audio.setDefaultInput(uid: uid)
            lastInputRequest = nil
            if preferences.mode != .disabled || inMeeting {
                isPaused = true
                protectionStatus = "Paused after microphone selection"
            }
            // An explicit action takes ownership away from the meeting.
            meeting?.input = RouteChange(beforeUID: nil)
            pendingRollback?.input = RouteChange(beforeUID: nil)
            updateSnapshot(try audio.snapshot())
        }
    }

    func selectOutput(_ uid: String) {
        perform {
            try audio.setDefaultOutput(uid: uid)
            meeting?.output = RouteChange(beforeUID: nil)
            pendingRollback?.output = RouteChange(beforeUID: nil)
            updateSnapshot(try audio.snapshot())
        }
    }

    func togglePause() {
        isPaused.toggle()
        refresh()
    }

    func toggleMeeting() {
        guard !isRestoring else { return }
        if inMeeting {
            endMeeting()
        } else {
            beginMeeting()
        }
    }

    private func beginMeeting() {
        perform {
            let current = try audio.snapshot()
            switch inputDecision(current, inMeeting: true, suspended: false) {
            case .needsPreference:
                throw MeetingError.details("Choose a preferred microphone in Settings before starting Meeting Mode.")
            case .unavailable:
                throw MeetingError.noSeparateMicrophone
            case .inactive, .keep, .use:
                break
            }
            let priorPause = isPaused
            isPaused = false
            lastInputRequest = nil
            meeting = Meeting(input: RouteChange(beforeUID: current.defaultInputUID),
                              output: RouteChange(beforeUID: current.defaultOutputUID),
                              priorPause: priorPause)
            do {
                try enforceInput(current)
                let available = Set(current.devices.filter { $0.canSetDefaultOutput }.map(\.uid))
                if let uid = RoutingPolicy.meetingOutput(preferences: preferences, availableUIDs: available,
                                                         currentUID: current.defaultOutputUID),
                   uid != current.defaultOutputUID {
                    try audio.setDefaultOutput(uid: uid)
                    meeting?.output.record(appliedUID: uid, replacing: current.defaultOutputUID)
                }
            } catch {
                let original = error
                do {
                    try beginRollback()
                } catch {
                    throw MeetingError.details(original.localizedDescription + " " + error.localizedDescription)
                }
                throw original
            }
            updateSnapshot(try audio.snapshot())
        }
    }

    private func endMeeting() {
        perform { try beginRollback() }
    }

    private func beginRollback() throws {
        guard let meeting else { return }
        self.meeting = nil
        isPaused = meeting.priorPause
        pendingRollback = meeting
        rollbackDeadline?.cancel()
        rollbackDeadline = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(1500))
            guard !Task.isCancelled, let self else { return }
            self.perform {
                defer {
                    self.pendingRollback = nil
                    self.scheduleRefresh()
                }
                try self.processRollback(self.audio.snapshot(), allowWaiting: false)
            }
        }
        try processRollback(audio.snapshot(), allowWaiting: true)
    }

    private func processRollback(_ current: MacAudioSnapshot, allowWaiting: Bool) throws {
        guard var rollback = pendingRollback else { return }
        var errors: [String] = []
        let inputUIDs = Set(current.devices.filter { $0.canSetDefaultInput }.map(\.uid))
        let outputUIDs = Set(current.devices.filter { $0.canSetDefaultOutput }.map(\.uid))
        let waitInput = allowWaiting && rollback.input.awaitingConfirmation(currentUID: current.defaultInputUID,
                                                                            availableUIDs: inputUIDs)
        let waitOutput = allowWaiting && rollback.output.awaitingConfirmation(currentUID: current.defaultOutputUID,
                                                                              availableUIDs: outputUIDs)
        if !waitInput {
            if let uid = rollback.input.restoration(currentUID: current.defaultInputUID, availableUIDs: inputUIDs) {
                do { try audio.setDefaultInput(uid: uid) }
                catch { errors.append("Could not restore the microphone. \(error.localizedDescription)") }
            }
            rollback.input = RouteChange(beforeUID: nil)
        }
        if !waitOutput {
            if let uid = rollback.output.restoration(currentUID: current.defaultOutputUID, availableUIDs: outputUIDs) {
                do { try audio.setDefaultOutput(uid: uid) }
                catch { errors.append("Could not restore the output. \(error.localizedDescription)") }
            }
            rollback.output = RouteChange(beforeUID: nil)
        }

        if waitInput || waitOutput {
            pendingRollback = rollback
            protectionStatus = "Waiting for macOS to settle the meeting routes"
        } else {
            pendingRollback = nil
            rollbackDeadline?.cancel()
            rollbackDeadline = nil
            lastInputRequest = nil
            scheduleRefresh()
        }
        if !errors.isEmpty { throw MeetingError.details(errors.joined(separator: " ")) }
    }

    private func enforceInput(_ current: MacAudioSnapshot) throws {
        switch inputDecision(current, inMeeting: inMeeting, suspended: isPaused) {
        case .inactive:
            lastInputRequest = nil
            protectionStatus = isPaused ? "Paused" : "Off"
        case .needsPreference:
            lastInputRequest = nil
            protectionStatus = "Choose a preferred microphone in Settings"
        case .unavailable:
            lastInputRequest = nil
            protectionStatus = "No built-in or wired microphone available"
        case .keep:
            lastInputRequest = nil
            protectionStatus = "Separate microphone selected"
        case .use(let uid):
            if let request = lastInputRequest, request.observedUID == current.defaultInputUID,
               request.targetUID == uid {
                protectionStatus = Date.now.timeIntervalSince(request.time) < 1
                    ? "Waiting for macOS to confirm the microphone" : "macOS has yet to confirm the microphone"
                return
            }
            protectionStatus = "Selecting separate microphone"
            do {
                try audio.setDefaultInput(uid: uid)
            } catch {
                protectionStatus = "Could not select the separate microphone"
                throw error
            }
            lastInputRequest = InputRequest(observedUID: current.defaultInputUID, targetUID: uid, time: .now)
            meeting?.input.record(appliedUID: uid, replacing: current.defaultInputUID)
            inputConfirmation?.cancel()
            inputConfirmation = Task { [weak self] in
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                self?.reconcile()
            }
        }
    }

    private func inputDecision(_ current: MacAudioSnapshot, inMeeting: Bool, suspended: Bool) -> InputDecision {
        RoutingPolicy.input(preferences: preferences,
                            microphones: current.devices.filter { $0.canSetDefaultInput }.map(microphone),
                            currentUID: current.defaultInputUID, inMeeting: inMeeting, suspended: suspended)
    }

    private func microphone(_ device: MacAudioDevice) -> Microphone {
        let kind: Microphone.Kind
        switch device.transport {
        case .builtIn: kind = .builtIn
        case .usb: kind = .wired
        case .bluetooth, .bluetoothLE: kind = .bluetooth
        default: kind = .other
        }
        return Microphone(uid: device.uid, kind: kind)
    }

    private func updateSnapshot(_ newSnapshot: MacAudioSnapshot) {
        if let snapshot,
           snapshot.defaultInputUID != newSnapshot.defaultInputUID ||
           snapshot.defaultOutputUID != newSnapshot.defaultOutputUID {
            lastChange = .now
        }
        meeting?.input.observe(newSnapshot.defaultInputUID)
        meeting?.output.observe(newSnapshot.defaultOutputUID)
        snapshot = newSnapshot
    }

    private func perform(clearOnSuccess: Bool = true, _ operation: () throws -> Void) {
        do {
            try operation()
            if clearOnSuccess { routingError = nil }
        } catch {
            if let current = try? audio.snapshot() { updateSnapshot(current) }
            routingError = error.localizedDescription
        }
    }

    private enum MeetingError: LocalizedError {
        case noSeparateMicrophone, details(String)
        var errorDescription: String? {
            switch self {
            case .noSeparateMicrophone: return "Select an available built-in or USB microphone before starting Meeting Mode."
            case .details(let message): return message
            }
        }
    }
}
