# HeadphoneKit security and privacy

The app is designed to operate locally. Audio routing uses device metadata and changes system defaults, with no need to record or transmit microphone audio. Device preferences stay in macOS user preferences. Bluetooth control, where available, communicates with the selected headset. App packaging includes a Bluetooth purpose string. Contact Apple’s notary service only during an explicitly configured release build.

| Surface | Risk | Control and verification |
|---|---|---|
| System audio defaults | A route change affects multiple applications or selects an unintended microphone. | Display current and preferred devices. Resolve stored device identifiers against available devices. Verify external changes, missing devices, intentional selection and call behavior on macOS. |
| Bluetooth control | Wrong-device selection, malformed frames or unacknowledged operations. | Match supported devices explicitly. Use bounded framing and protocol parsing, timeouts and error states. Confirm permission denial and validate disconnects or firmware differences on physical hardware. |
| Diagnostics | Device names or identifiers may disclose personal information. | Keep diagnostics local. Strip device identifiers, addresses and names before sharing diagnostic output. |
| macOS permissions | Authorization or broader entitlements could increase exposure. | Include the Bluetooth purpose string and use public APIs. The packaging script declares zero entitlements, so App Sandbox is off for this distribution path. Check the finished app’s entitlements and Bluetooth prompt. |
| Build and release | Compromised build action, leaked credentials or incorrectly signed artifact. | Pin CI actions to commit SHAs, use read-only source permissions, disable checkout credential persistence and keep signing secrets in the release Mac’s keychain. Release builds can enable hardened runtime, timestamp the signature and staple an accepted notarization ticket. |

Use the [hardware validation checklist](docs/testing/macos-validation.md) to record macOS and headset results. Source-level implementation checks and tests do not establish TCC behavior, Gatekeeper acceptance or physical hardware security. Developer ID signing and notarization require release credentials. Independent security review and binary inspection remain pending.

Report a suspected vulnerability to the repository maintainers privately with the app version, a minimal reproduction and redacted diagnostics.
