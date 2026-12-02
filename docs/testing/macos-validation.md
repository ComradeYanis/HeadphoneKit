# macOS and hardware validation

## Build and launch

Use macOS 15 or later with Xcode selected as the active developer toolchain.

```sh
xcodebuild -version
xcrun swift --version
xcrun swift test
Scripts/package-macos.sh
```

The script writes `dist/HeadphoneKit-0.1.0-<architecture>.zip`. On the Mac that built it, expand the archive, move `HeadphoneKit.app` to Applications and open it. The app appears in the menu bar. The default package uses an ad hoc signature for local development. Use a Developer ID signed and notarized build for distribution.

For a distribution build, install the Developer ID Application certificate and its private key on the release Mac, then store the notary credentials as a keychain profile using `xcrun notarytool store-credentials`. Keep Apple credentials and private keys out of the repository. [Apple notarization workflow](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow)

```sh
HEADPHONEKIT_SIGN_IDENTITY="Developer ID Application: YOUR NAME (TEAMID)" \
HEADPHONEKIT_NOTARY_PROFILE="HeadphoneKit" \
Scripts/package-macos.sh
```

Expand the release archive on a separate Mac. Run `syspolicy_check distribution HeadphoneKit.app` and `xcrun stapler validate HeadphoneKit.app`. Confirm the first launch and Bluetooth permission prompt with standard macOS security settings.

## Compatibility matrix

| Environment | Coverage goal | Observed status |
|---|---|---|
| macOS 15, Apple Silicon | Compile, run automated tests, package and manually launch | Pending macOS runner and physical Mac |
| macOS 15, Intel | Compile, run automated tests, package and manually launch | Pending macOS runner and physical Mac |
| macOS 27, Apple Silicon | Compile, run automated tests, package and manually launch | Pending macOS runner and physical Mac |
| WH-1000XM6, exact firmware to be recorded | Routing, call audio and available Sony controls | Pending physical test |
| Another Bluetooth headset | Manufacturer-independent routing and call audio | Pending physical test |
| Built-in and external USB microphones | Preference, temporary fallback and reconnect | Pending physical test |

The GitHub-hosted runner matrix targets compilation and automated tests. Record the Xcode version and runner image for a passing run. Run audio and Bluetooth acceptance checks with a physical device. [GitHub-hosted runners](https://docs.github.com/en/actions/reference/runners/github-hosted-runners) · [macOS 27 runner image](https://blog.github.com/changelog/2026-10-15-xcode-27-runner-image-generally-available/) · [Current macOS versions](https://support.apple.com/en-ie/109033)

## Test setup

Record the app commit, build architecture, macOS version, Mac model, headset model and firmware, meeting app or browser version, and all audio devices in use. Pair the headset through System Settings. Keep the headset, volume, source audio and listening position constant across the call comparisons. Use a stereo channel-identification track as well as normal music.

| ID | Exercise | Expected observation |
|---|---|---|
| AUDIO-01 | Choose headset output and Mac microphone. Switch input to USB and back. | Input and output selections are independent in the app and System Settings. |
| AUDIO-02 | Enable preferred-microphone protection, change the default input in System Settings, and time recovery. | Default input returns to the configured mic without repeated route changes. Record latency against the <2 s target. |
| AUDIO-03 | Remove the preferred USB mic mid-call, reconnect it, then disconnect the headset. | If configured, an available separate microphone is used as fallback. Reconnect honors the applicable preference. Record audible interruption and the exact defaults. |
| AUDIO-04 | Disable or suspend protection and deliberately choose the headset mic. | Intentional changes remain in effect while protection is disabled or suspended. |
| AUDIO-05 | Relaunch the app and sleep/wake the Mac while routes change. | Preferences survive restart, diagnostics refresh and routing recovers without persistent churn. |
| CALL-01 | Compare playback outside a call, in a call using the headset mic, and in a call using the Mac or USB mic. | Capture output device, channels, nominal format and listening result for every baseline. Treat audible stereo and quality as observations alongside formats. |
| CALL-02 | On Teams, Zoom and browser meetings, test system-default input and explicit headset-mic input. | Record which applications follow the system default. Explicit selection may override the system route. |
| CALL-03 | If manual Meeting Mode is present, turn it on and off while changing a route externally. | Only routes owned by Meeting Mode are restored when the previous device is available. |
| SONY-01 | If Sony controls are present, launch with an already-paired XM6, then repeat with the headset connected after launch. | Identify the headset and corroborate battery and noise state with the headset or Sony app. |
| SONY-02 | Use ANC, ambient, off and supported ambient levels, then operate the headset’s physical control. | Verify each supported change at the headset and subsequent hardware state changes in the app. |
| SONY-03 | Disconnect the headset while issuing a command, reconnect it, then repeat with multipoint and a phone. | Verify errors and reconnection behavior, recording any conflicts with the phone or other companion. |
| PRIV-01 | Deny Bluetooth permission when controls are first requested. | The app presents an actionable state and audio routing remains usable. |
| UI-01 | Navigate using keyboard and VoiceOver in light/dark mode and with Reduced Motion. | Device selection, protection and status are reachable and announced. |
| PERF-01 | Measure idle CPU and memory over five minutes. Time menu response and Sony acknowledgements if present. | Record observed values against the specification’s targets, with device/OS and measurement method. |

For each test record **Pass**, **Fail**, **Blocked**, or **Feature absent**, then attach reproduction steps and the observation. For call tests, exclude meeting credentials, participant information and captured speech. Format and transport properties provide context for listening results. They do not establish an active Bluetooth codec.
