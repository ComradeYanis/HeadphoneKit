# HeadphoneKit implementation status

Source alpha for macOS 15 and later. This snapshot includes source, a Git repository bundle, the original specification, validation instructions, and a native packaging script. All macOS integration and physical results are pending.

| Backlog | Scope | Implementation | Verification |
|---|---|---|---|
| RES-001, RES-002, RES-003 | Precedents, Core Audio, Sony protocol | Research and licensing documented | Public sources and upstream fixtures reviewed |
| ARC-001 | Module boundaries and state models | Implemented | Portable modules built |
| AUD-001, AUD-002 | Audio discovery and independent defaults | Implemented in Core Audio target | Native and hardware pending |
| AUD-003, AUD-004 | System microphone preference and diagnostics | Implemented, including pauses and fallback | Policy tests pass. Core Audio and call app checks pending |
| BT-001, SNY-001 | Bluetooth Classic service and Sony session | Implemented from source evidence | Mac SDK and physical XM6 pending |
| SNY-002, SNY-003 | Noise modes, ambient level and battery | Implemented for recognized Sony reports | Portable frame fixtures pass. Hardware pending |
| UI-001 | Menu bar and settings | Implemented in SwiftUI | Launch, VoiceOver, keyboard and appearance pending |
| QA-001 | XM6, sleep/wake, multipoint and call quality | Hardware checklist prepared | Requires equipment |
| AUT-001 | Meeting Mode | Manual switch and conditional restoration | Policy tests pass. Route timing and native behavior pending |
| AUT-002, UI-002 | Profiles, automatic triggers, App Intents and public controls | Deferred beyond source alpha. Launch at login implemented | Login behavior pending |
| AUD-005, RES-004 | Virtual input and LE Audio | Research only | No verified benefit or supported pairing claimed |
| REL-001 | Packaging, CI, Developer ID and notarization | Script and workflow included | Script and metadata static checks pass. Native package and signing pending |
| DEV-002, IOS-001 | More manufacturers and mobile companion | Deferred beyond source alpha | Manufacturer-independent audio remains part of macOS implementation |

## Acceptance

- [ ] Confirm Sony handshake, live battery/ANC updates, level changes, hardware controls, and reconnect.
- [ ] Confirm independent system defaults, fallback, and route repair with real devices.
- [x] Document meeting app routing scope and manual choice.
- [ ] Demonstrate stereo playback during physical calls with a separate microphone.
- [ ] Verify macOS menu bar, keyboard access, VoiceOver, and startup.
- [x] Run portable automated tests.
- [ ] Build, launch and package a native macOS app.
- [ ] Sign for distribution and notarize.

[Validation report](docs/testing/results.md) · [macOS checklist](docs/testing/macos-validation.md) · [Blockers](BLOCKERS.md) · [Roadmap](ROADMAP.md)
