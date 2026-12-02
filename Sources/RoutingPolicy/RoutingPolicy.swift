import Foundation

public enum ProtectionMode: String, CaseIterable, Codable, Sendable {
    case disabled, builtIn, external, selected, automatic

    public var title: String {
        switch self {
        case .disabled: return "Off"
        case .builtIn: return "Prefer Mac microphone"
        case .external: return "Prefer wired microphone"
        case .selected: return "Keep selected microphone"
        case .automatic: return "Use preferred available microphone"
        }
    }
}

public struct Microphone: Equatable, Sendable {
    public enum Kind: Sendable {
        case builtIn, wired, bluetooth, other
    }

    public let uid: String
    public let kind: Kind

    public init(uid: String, kind: Kind) {
        self.uid = uid
        self.kind = kind
    }

    public var isVerifiedSeparate: Bool { kind == .builtIn || kind == .wired }
}

public struct RoutingPreferences: Codable, Equatable, Sendable {
    public var mode: ProtectionMode = .disabled
    public var preferredInputUID: String?
    public var fallbackInputUID: String?
    public var meetingOutputUID: String?
    public var fallbackOutputUID: String?

    public init() {}
}

public enum InputDecision: Equatable, Sendable {
    case inactive, needsPreference, unavailable, keep(String), use(String)
}

public enum RoutingPolicy {
    public static func input(
        preferences: RoutingPreferences,
        microphones: [Microphone],
        currentUID: String?,
        inMeeting: Bool,
        suspended: Bool
    ) -> InputDecision {
        let mode = preferences.mode == .disabled && inMeeting ? .automatic : preferences.mode
        guard !suspended, mode != .disabled else { return .inactive }

        let available = microphones.filter(\.isVerifiedSeparate).sorted { $0.uid < $1.uid }
        let preferred = available.first { $0.uid == preferences.preferredInputUID }
        let fallback = available.first { $0.uid == preferences.fallbackInputUID }
        let current = available.first { $0.uid == currentUID }
        let builtIn = available.filter { $0.kind == .builtIn }
        let wired = available.filter { $0.kind == .wired }

        let candidate: Microphone?
        switch mode {
        case .disabled:
            return .inactive
        case .builtIn:
            candidate = builtIn.first { $0 == preferred } ?? builtIn.first { $0 == current }
                ?? builtIn.first ?? fallback ?? current ?? available.first
        case .external:
            candidate = wired.first { $0 == preferred } ?? wired.first { $0 == current }
                ?? wired.first ?? fallback ?? current ?? builtIn.first
        case .selected:
            guard preferences.preferredInputUID != nil else { return .needsPreference }
            candidate = preferred ?? fallback ?? current ?? builtIn.first ?? wired.first
        case .automatic:
            candidate = preferred ?? fallback ?? current ?? builtIn.first ?? wired.first
        }

        guard let candidate else { return .unavailable }
        return candidate.uid == currentUID ? .keep(candidate.uid) : .use(candidate.uid)
    }

    public static func meetingOutput(
        preferences: RoutingPreferences,
        availableUIDs: Set<String>,
        currentUID: String?
    ) -> String? {
        if let preferred = preferences.meetingOutputUID, availableUIDs.contains(preferred) {
            return preferred
        }
        if let currentUID, availableUIDs.contains(currentUID) {
            return currentUID
        }
        if let fallback = preferences.fallbackOutputUID, availableUIDs.contains(fallback) {
            return fallback
        }
        return nil
    }
}

/// Restores a route only when the system still uses the last route we wrote.
public struct RouteChange: Equatable, Sendable {
    public let beforeUID: String?
    public private(set) var appliedUID: String?
    private var previousObservedUID: String?
    private var confirmed = false

    public init(beforeUID: String?) {
        self.beforeUID = beforeUID
    }

    public mutating func record(appliedUID: String, replacing observedUID: String?) {
        self.appliedUID = appliedUID
        previousObservedUID = observedUID
        confirmed = false
    }

    public mutating func observe(_ currentUID: String?) {
        if let appliedUID, currentUID == appliedUID { confirmed = true }
    }

    public func awaitingConfirmation(currentUID: String?, availableUIDs: Set<String>) -> Bool {
        guard let appliedUID, let beforeUID, appliedUID != beforeUID, !confirmed else { return false }
        return currentUID == previousObservedUID && availableUIDs.contains(appliedUID)
            && availableUIDs.contains(beforeUID)
    }

    public func restoration(currentUID: String?, availableUIDs: Set<String>) -> String? {
        guard let beforeUID, let appliedUID, appliedUID == currentUID,
              beforeUID != appliedUID, availableUIDs.contains(beforeUID) else { return nil }
        return beforeUID
    }
}
