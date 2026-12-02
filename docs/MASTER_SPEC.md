# HeadphoneKit — Universal Apple Headphone Integration

> Master specification and execution prompt for the orchestrator agent.

## 1. Mission

Design, implement, test and deliver a native application providing third-party headphones with an Apple-like integration experience. Start with macOS and Sony WH-1000XM6; support additional manufacturers through adapters without changing the application core. Treat iOS/iPadOS as separate platform targets.

Primary differentiator: preserve high-quality stereo playback during calls by independently managing input and output, preferably using the MacBook or an external microphone instead of the headset microphone. Also provide native ANC, ambient sound, battery and device controls, profiles and automation.

## 2. Orchestrator instructions

Act as principal architect, technical project manager and integration coordinator. Inspect the execution environment, repositories, tools, macOS build capabilities and permissions. Research, delegate, implement, compile, test, review and package the application wherever possible. Do not stop at documentation.

- Use verified documentation and actual source code; never invent APIs, protocol commands or hardware capabilities.
- Separate verified behavior from hypotheses; maintain Architecture Decision Records (ADRs).
- Compare existing projects before deciding whether to extend one or build independently.
- Review licenses, pin dependencies and preserve attribution.
- Do not use private Apple APIs, kernel modifications, security bypasses or require disabling SIP/Gatekeeper.
- No mandatory backend, account, analytics or internet connection.
- Simulated hardware tests do not count as physical validation.
- Continue independent work when hardware or credentials are unavailable; document blockers.
- Escalate unavailable credentials, physical hardware, irreversible actions, licensing conflicts or material product-direction decisions.

## 3. Platform strategy

- Primary: macOS 15 proposed minimum; assess macOS 14 feasibility. Support Apple Silicon and Intel where compatible with the target OS. Verify latest stable macOS.
- Native menu bar, settings, keyboard shortcuts, App Intents, Shortcuts and Control Center integration only where public APIs permit.
- Secondary: iOS/iPadOS companion applications. Investigate CoreBluetooth, ExternalAccessory, AVAudioSession, WidgetKit, App Intents, iCloud preferences, LE Audio and high-quality Bluetooth recording APIs. Do not assume global routing control is available on mobile.

## 4. Research and references

Review these candidate references; verify availability, ownership, licenses and actual capabilities before reuse:

- [XM6 Control](https://github.com/ruimartins23/xm6-control)
- [Open Sound Connect](https://opensoundconnect.app/)
- [SonyBridge](https://github.com/AmitRajput-Dev/SonyBridge)
- [HeadBridge](https://github.com/herenickname/HeadBridge)
- [SonyHeadphonesClient](https://github.com/mos9527/SonyHeadphonesClient)
- [Gadgetbridge](https://codeberg.org/Freeyourgadget/Gadgetbridge)
- Apple: [Core Audio](https://developer.apple.com/documentation/coreaudio/), [IOBluetooth](https://developer.apple.com/documentation/iobluetooth), [CoreBluetooth](https://developer.apple.com/documentation/corebluetooth), [AVAudioSession](https://developer.apple.com/documentation/avfaudio/avaudiosession), [App Intents](https://developer.apple.com/documentation/appintents), [WidgetKit](https://developer.apple.com/documentation/widgetkit).

Investigate A2DP, AVRCP, HFP/HSP, Bluetooth Classic, RFCOMM, SDP, BLE, LE Audio, LC3, AAC, SBC, LDAC, Core Audio HAL, AudioServerPlugIn, AudioDriverKit, virtual devices and device property listeners. For each, record capabilities, public API accessibility, XM6 compatibility, permissions, limitations and hardware validation status.

Research deliverables under `docs/research/`: `bluetooth-protocols.md`, `apple-audio-stack.md`, `sony-xm6.md`, `competitor-analysis.md`, `dependency-licenses.md`, `platform-limitations.md`, `hardware-validation.md`.

## 5. Architecture

Use Swift, SwiftUI, Swift Concurrency, Swift Package Manager, Core Audio, IOBluetooth, CoreBluetooth where appropriate, XCTest/Swift Testing, App Intents, OSLog and UserDefaults. Use Keychain only for sensitive information. No Electron, React Native, Flutter or backend without an ADR.

Three independent systems:

| System | Responsibility |
|---|---|
| DeviceKit | Manufacturer adapters, protocol transport, ANC, EQ, battery |
| AudioKit | Independent system audio routing, microphone management, diagnostics |
| AutomationKit | Profiles, meeting mode, rules, lifecycle events |

Layers: presentation (menu bar, windows, settings, accessibility); application (device management, routing, profiles, automation); domain (headphone, audio device, capabilities, noise control, policies, state, events); infrastructure (HAL, transports, adapters, persistence, logs).

Manufacturer adapters must not depend on UI. Audio routing must work without a manufacturer adapter. Isolate transport from parsing, use asynchronous hardware communication, explicit capability discovery, observable state and actors or equivalent synchronization. Test business logic without hardware. Hide unsupported features or mark them unavailable.

### Repository layout (proposed)

```text
HeadphoneKit/
├── Apps/HeadphoneKitMac/
├── Apps/HeadphoneKitMobile/
├── Packages/
│   ├── HeadphoneCore/
│   ├── DeviceRegistry/
│   ├── BluetoothTransport/
│   ├── HeadphoneProtocols/
│   ├── SonyAdapter/
│   ├── AudioRouting/
│   ├── AudioDiagnostics/
│   ├── AutomationEngine/
│   ├── ProfileManager/
│   ├── Persistence/
│   └── SharedUI/
├── Tests/{Unit,Integration,ProtocolFixtures,Hardware,EndToEnd}/
├── Tools/{DiagnosticsCLI,ProtocolInspector}/
├── Scripts/
├── Configuration/
├── docs/{architecture,research,adr,protocols,testing,user-guide}/
├── .github/workflows/
├── AGENTS.md
├── README.md
├── SECURITY.md
├── CONTRIBUTING.md
├── THIRD_PARTY_NOTICES.md
└── LICENSE
```

Add Bose/Sennheiser/other adapters only when meaningful contracts or implementations exist.

## 6. Manufacturer adapter contract

Illustrative interface; refine during architecture work:

```swift
public protocol HeadphoneAdapter: Sendable {
    var manufacturer: Manufacturer { get }
    func discoverDevices() async throws -> [HeadphoneDevice]
    func connect(to device: HeadphoneDevice) async throws
    func disconnect() async
    func capabilities() async throws -> DeviceCapabilities
    func readState() async throws -> HeadphoneState
    func setNoiseControl(_ mode: NoiseControlMode) async throws
    func setAmbientLevel(_ level: Int) async throws
    func events() -> AsyncStream<DeviceEvent>
}
```

Discover capabilities per model/firmware: ANC, ambient sound and level, off, adaptive modes, battery, charging, EQ, Speak-to-Chat, multipoint, connected devices, power-off, wearing detection, touch controls and manufacturer-specific settings.

## 7. Sony WH-1000XM6 adapter

**P0:** detect paired/connected devices; establish control connection; read/change ANC and ambient state; adjust ambient level; read battery; receive events; recover disconnects; synchronize physical button changes.

**P1:** EQ/presets, Speak-to-Chat, multipoint, listening modes, automatic power-off, wearing detection and other verified features.

Investigate device identification, SDP/RFCOMM channel discovery, handshake, framing, escaping, checksums, sequence IDs, acknowledgements, timeouts, serialization, unsolicited events, reconnection and firmware compatibility. Create verified protocol fixtures or captures from owned hardware. Malformed packets must not crash the application. Firmware flashing is excluded.

## 8. Audio routing engine — primary differentiator

A2DP provides high-quality playback; activating a conventional Bluetooth headset microphone can cause HFP mode and degraded playback. Preserve stereo using a separate physical microphone. Do not claim that software can guarantee simultaneous high-quality playback and headset microphone use.

Use Core Audio to enumerate inputs/outputs, identify Bluetooth devices, read/set default devices, observe device additions/removals and changes in default devices/formats, resolve stable UIDs, handle unavailable preferences and restore routing.

Investigate `AudioObjectGetPropertyData`, `AudioObjectSetPropertyData`, `AudioObjectAddPropertyListenerBlock`, `kAudioHardwarePropertyDefaultInputDevice`, `kAudioHardwarePropertyDefaultOutputDevice`, `kAudioDevicePropertyDeviceUID`, `kAudioDevicePropertyTransportType`. Verify deployment-target availability.

### Microphone protection

Modes: disabled, prefer built-in, prefer external, lock selected, automatically select preferred available microphone. Configure fallback input/output independently. Debounce changes, prevent loops, respect intentional changes, allow temporary suspension, restore prior state where safe and avoid interrupting calls.

System default input is not binding on apps explicitly choosing another device. Do not advertise universal locking or reliable override detection without evidence.

## 9. Stereo Protection and diagnostics

Basic mode: separate physical input/output devices. Enhanced mode: research virtual microphones, AudioServerPlugIn, AudioDriverKit, aggregate devices and application-specific integrations. Only implement a virtual microphone if its benefits justify complexity.

```text
Physical microphone → optional audio processing → virtual microphone → meeting app
```

Never activate the Sony microphone while protection is enabled unless explicitly configured. Do not claim A2DP is bidirectional, AAC/LDAC solves HFP, or LC3 is available without end-to-end validation. No codec forcing or custom Bluetooth driver in MVP.

Diagnostics: selected devices, transport, sample rate, channels, stream format, protection status, detected degradation, last change, active codec only if reliably accessible. Distinguish observed properties from inferred profiles; nominal sample rate alone does not prove audio quality.

## 10. Meeting Mode

Targets: Teams, Zoom, Google Meet, Slack, Discord, FaceTime, Webex.

On verified meeting start: check headphones, select preferred output and separate microphone, apply profile, monitor routing, restore prior settings after meeting where safe. Profiles: maximum ANC, ambient awareness, balanced listening, no ANC change, custom routing.

Application launch is not evidence of an active call. Assess browser meetings separately. If reliable detection is unavailable, implement manual Meeting Mode. Do not request unnecessary accessibility, screen recording or browser permissions.

## 11. Profiles and automation

Profiles: Office (ANC + preferred mic + protection), Meeting (custom input/ambient), Music (quality + EQ), Travel (ANC), Awareness (ambient level).

Triggers: connection/disconnection, device changes, application launch/termination, verified meeting state, sleep/wake, manual shortcuts, schedules, Focus where supported.

Engine: deterministic evaluation, priorities, conflict resolution, manual override, debouncing, history, recursion prevention and clear explanations.

## 12. Native UI

Menu bar: connected model, battery, ANC/ambient/off, ambient slider, microphone, output, protection status, profile and quick settings.

Main window: Overview, Devices, Noise Control, Audio Routing, Profiles, Automations, Diagnostics, Settings.

Native SwiftUI, light/dark appearance, system typography, keyboard navigation, VoiceOver, Reduced Motion, responsive layout and clear permission/error states. Investigate MenuBarExtra, App Intents, shortcuts, Control Center, Spotlight and login items. Use menu bar alternatives where native integrations are unavailable. Never inject controls into private Apple UI.

Illustrative layout (not implemented):

```text
HeadphoneKit                        Settings
WH-1000XM6                          Battery: —
[ ANC ] [ Ambient ] [ Off ]
Ambient level                       ──●────
Output                              Sony WH-1000XM6
Microphone                          MacBook Microphone
Stereo Protection                   [ On ]
Active profile                      Office / Meetings
```

## 13. Security and privacy

Local-first; no account, mandatory internet, backend, analytics, audio recording/retention or microphone transmission by default. Minimize permissions; explain them; opt-in redacted diagnostics; robust protocol parsing; no privileged daemon without ADR. Assess App Sandbox, Hardened Runtime, Developer ID, notarization, dependency vulnerabilities, entitlements and TCC. Document distribution outside sandbox if justified. No private APIs or bypasses.

## 14. Agent delegation

| Agent | Ownership | Deliverables |
|---|---|---|
| 01 Principal Architect | Contracts, boundaries, ADRs, dependencies | Architecture, graph, standards |
| 02 Bluetooth Engineer | Transport, Sony protocol, discovery, fixtures | BluetoothTransport, SonyAdapter, hardware instructions |
| 03 macOS Audio Engineer | Core Audio, routing, protection, diagnostics | AudioRouting, AudioDiagnostics, virtual mic research |
| 04 Native App Engineer | SwiftUI, menu bar, settings, accessibility, intents | Installable app, integration tests |
| 05 Automation Engineer | Events, profiles, meeting mode, conflicts | AutomationEngine, ProfileManager, tests |
| 06 UX/UI Designer | Journeys, layouts, states, accessibility | Screen/component specifications |
| 07 QA Engineer | Unit/integration/hardware tests, audio quality | Suites, reports, compatibility matrix |
| 08 Security/Release Engineer | Threat model, permissions, CI, signing, licenses | Security report, pipelines, release artifacts |
| 09 Apple Platform Researcher | Mobile, LE Audio, controls, sync | Verified capability matrix, mobile proposal |
| 10 Independent Reviewer | Architecture, concurrency, failure handling, tests | Independent review; never approve own implementation |

## 15. Roadmap and dependencies

1. **Phase 0 — Research:** competitor/license analysis, protocols, API matrix, architecture, risks, build-vs-extend decision.
2. **Phase 1 — Independent proofs of concept:** A: enumerate devices, select input/output, observe changes, restore mic. B: connect XM6, read battery/ANC, change ANC, handle disconnects. No UI prerequisite.
3. **Phase 2 — MVP:** integrate Sony adapter, routing, protection, native menu bar, preferences, diagnostics and tests; deliver alpha.
4. **Phase 3 — Reliability:** profiles, meeting mode, reconnect, sleep/wake, policies, intents, shortcuts, diagnostics.
5. **Phase 4 — Other manufacturers:** select next device by protocol/license/hardware availability, demand and complexity. Candidates XM5, XM4, WF, Bose QuietComfort Ultra, Sennheiser Momentum, JBL Tour. No support claim without validation.
6. **Phase 5 — Mobile:** implement verified iOS/iPadOS capabilities, assess sync; no unsupported routing mechanisms.
7. **Phase 6 — Release:** security, accessibility, performance, physical validation, signing, notarization, distribution, documentation.

Critical path: research/contracts → parallel Bluetooth and audio PoCs → native UI and automation → integration/QA → macOS alpha.

## 16. Initial backlog

| ID | Task | Priority |
|---|---|---|
| RES-001 | Existing projects and licenses | P0 |
| RES-002 | macOS audio API feasibility | P0 |
| RES-003 | Sony XM6 protocol | P0 |
| ARC-001 | Architecture and shared contracts | P0 |
| AUD-001 | Audio device discovery | P0 |
| AUD-002 | Independent input/output selection | P0 |
| AUD-003 | Persistent mic protection | P0 |
| AUD-004 | Audio diagnostics | P0 |
| BT-001 | Bluetooth transport | P0 |
| SNY-001 | XM6 handshake | P0 |
| SNY-002 | ANC/ambient | P0 |
| SNY-003 | Battery/device state | P0 |
| UI-001 | Native menu bar | P0 |
| QA-001 | Physical XM6 validation | P0 |
| AUT-001 | Meeting Mode | P1 |
| AUT-002 | Profiles | P1 |
| UI-002 | Native system integrations | P1 |
| AUD-005 | Virtual microphone feasibility | P1 |
| REL-001 | Signing/notarization | P1 |
| DEV-002 | Additional manufacturer support | P2 |
| IOS-001 | Mobile companion | P2 |
| RES-004 | LE Audio feasibility | P3 |

## 17. Testing

Unit: codecs, malformed frames, capabilities, routing/fallback decisions, priorities, state transitions, persistence, retries.

Integration: transport/protocol, audio device changes, UI state, preference restoration, simulated disconnects, sleep/wake.

Physical equipment: XM6, Apple Silicon Mac, supported macOS, built-in microphone, external mic where available, another Bluetooth headset.

Scenarios: pairing; startup with connected headphones; connect after launch; ANC and hardware buttons; battery; music; Teams/Zoom/browser meetings; concurrent music/call; explicit Sony microphone selection; unplug preferred mic mid-call; disconnect; sleep/wake; multipoint; iPhone connection; app termination/restart; denied permissions; firmware variations.

Audio validation baselines: playback without calls; playback with Sony mic active; built-in mic; external mic; protection enabled. Compare observable formats, channels, routing and controlled listening; objective acoustic measurements where practical. Do not infer identical quality from sample rate alone.

## 18. MVP acceptance criteria

- [ ] Detect connected XM6, display verified battery/state, change ANC/ambient, synchronize hardware changes, recover disconnects.
- [ ] Enumerate and independently select system input/output; persist preferred mic; recover unexpected default changes; handle missing devices safely.
- [ ] Explain application-specific routing limitations; detect overrides only where observable.
- [ ] Demonstrate high-quality stereo with a separate microphone in supported calls on physical hardware.
- [ ] Native responsive accessible menu bar; clear routing/protection indicators; configurable startup; no unnecessary windows.
- [ ] Modular architecture; real macOS build; passing automated tests; protocol limitations documented; no critical security findings; license compliance; accurate UI claims.
- [ ] Installable app bundle; packaging scripts; installation guide; known limitations and compatibility report.
- [ ] Signing/notarization complete or explicitly blocked by missing credentials.

Hardware-blocked criteria must remain visibly unverified; do not classify an unvalidated build as production-ready.

## 19. Proposed performance targets

Idle CPU <1%; idle memory <100 MB where practical; UI response <100 ms; typical headphone acknowledgement <500 ms where hardware permits; preferred mic recovery <2 s in supported conditions. Avoid high-frequency polling, unnecessary mic activation, sustained idle spikes and uncontrolled memory growth. Measure on documented reference hardware; these are targets, not results.

## 20. CI/CD and project management

Git, protected main, feature branches, PRs, automated builds/tests, static analysis, dependency review, release packaging. Build on actual macOS with appropriate Xcode; Linux-only execution does not establish macOS compilation.

Each task: ID, description, owner, priority, dependencies, acceptance criteria, implementation/test/hardware status and PR. P0 essential; P1 reliability; P2 extensions; P3 experimental.

Maintain `PROJECT_STATUS.md`, `ROADMAP.md`, `CHANGELOG.md`, `BLOCKERS.md`, `RISK_REGISTER.md`, `AGENTS.md`.

## 21. Out of scope for initial release

Custom Bluetooth or headphone firmware, replacement of Apple Bluetooth stack, kernel interception, unsupported codec forcing, AirPods impersonation, private Apple protocol emulation, mandatory cloud, global iOS microphone interception, guaranteed app-independent routing overrides, universal manufacturer coverage and firmware updates.

## 22. Final deliverables

Source code; repository; architecture/research/ADRs; automated tests and reports; hardware checklist and compatibility matrix; build instructions; installable macOS application; release packaging; security report; third-party notices; known limitations; future roadmap.

## 23. First execution instructions

Inspect environment and tools. Initialize documentation/backlog. Delegate Bluetooth protocol research and Core Audio proof of concept in parallel. Review existing projects before committing to strategy. Finalize shared contracts from evidence. Implement and integrate without unnecessary approvals. Prioritize the manufacturer-independent audio engine over cosmetic controls. Deliver functioning software, not merely plans.

## 24. Assumptions and limitations at handoff

- HeadphoneKit is a working name; trademark availability has not been checked.
- macOS 15 minimum, Swift architecture, ten-agent organization and performance targets are proposals, not user-mandated requirements.
- Reference projects and current API/firmware compatibility require independent verification.
- No builds, code implementation or physical hardware tests have been performed in preparing this specification.
- A macOS build environment, physical XM6 and eventually signing credentials are required.
- Full AirPods parity, universal microphone locking, native Control Center parity and global mobile routing are not guaranteed.
- Qualitative feasibility: native Sony controls and independent Core Audio routing have existing precedents; persistent default routing is feasible with limitations; meeting detection, virtual microphones, Control Center and mobile control require validation. No numerical feasibility probabilities are asserted.
