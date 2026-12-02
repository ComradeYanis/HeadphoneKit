# HeadphoneKit

HeadphoneKit is a native macOS menu-bar app for independently selecting headphones and a microphone for calls. Stereo Protection keeps a compatible separate microphone as the macOS default. The Sony WH-1000XM6 adapter adds ANC, ambient sound, and battery controls over Bluetooth Classic.

**Status:** Source alpha. The app builds and packages on macOS CI. App launch and XM6 hardware verification are pending. See [implementation status](PROJECT_STATUS.md) and the [validation checklist](docs/testing/macos-validation.md).

## Install with Homebrew

The source alpha builds locally with Xcode 16 or later on macOS 15 or later. Open Xcode once to finish setup. If Command Line Tools are selected, the build uses Xcode from /Applications/Xcode.app. For a custom location, select that Xcode in Xcode → Settings → Locations or set `DEVELOPER_DIR` for the install command.

```sh
brew tap ComradeYanis/headphonekit https://github.com/ComradeYanis/HeadphoneKit.git
brew install ComradeYanis/headphonekit/headphonekit
headphonekit
```

The formula installs an ad hoc signed menu-bar app in Homebrew and exposes the `headphonekit` launcher. To remove it, run `brew uninstall ComradeYanis/headphonekit/headphonekit`.

## Build and install manually

On a Mac running macOS 15 or later, install Xcode with the matching macOS SDK and select its command-line tools. From the project root:

```sh
swift test
Scripts/package-macos.sh
```

The packaging script places an app archive in `dist/`. On the Mac where you built it, extract the ZIP, move `HeadphoneKit.app` into Applications, and open it. The app appears as a headphones icon in the menu bar. The default build is ad hoc signed for local development. See the [release instructions](docs/testing/macos-validation.md) for Developer ID signing and notarization.

If you have the Git bundle, `git clone HeadphoneKit.git.bundle HeadphoneKit` recreates the repository and its commits offline. On Linux, `swift test` builds the portable routing policy and Sony frame codec tests only.

## Use with calls

1. Pair the headphones in macOS Bluetooth settings and connect them.
2. Choose the headphones as **Output** and the Mac or a USB microphone as **Microphone**.
3. Set **Stereo Protection** to **Prefer Mac microphone** or select a preferred microphone in the app’s settings.
4. In your meeting app, choose **System Default** or explicitly choose that same Mac or USB microphone. Confirm the output device in the meeting app if it saves its own route.
5. Use **Start Meeting Mode** to apply the saved routing on demand. Closing the meeting app alone leaves manual Meeting Mode active. Use **End Meeting Mode** to request restoration of the routes it changed and still controls.

The app reads Core Audio device names, channels, sample rates, and stream formats without recording audio. Those properties help diagnose route changes. Validate Bluetooth audio quality by controlled listening and route checks on a Mac.

See the [user guide](docs/user-guide/routing.md), [architecture](docs/architecture/overview.md) and [security report](SECURITY.md).
