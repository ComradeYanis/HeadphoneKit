# Platform and integration decisions

| Capability | Public path | Status |
|---|---|---|
| macOS menu bar | SwiftUI MenuBarExtra | Implemented in source. Native runtime and accessibility pending |
| Login item | ServiceManagement SMAppService.mainApp with user approval | Implemented in source. Install and launch validation pending |
| Apple shortcuts and controls | App Intents and WidgetKit. Apple documents placement of macOS app controls in Control Center or the menu bar on supporting versions | Requires an extension and supported SDK/OS testing. The menu-bar app works independently of this extension |
| Virtual microphone | Audio Server plug-in or AudioDriverKit/DriverKit extension | Defer until measured benefit. Installation, security, lifecycle, entitlements, latency and microphone permission add scope |
| Aggregate devices | Core Audio aggregate devices | Research-only. Cannot be used as evidence of two-way high-quality Bluetooth |
| iOS/iPadOS audio | AVAudioSession route capabilities and preferred input within the owning app session | No verified global routing or cross-app override. Capability-test each supported route |
| iOS high-quality recording | AVAudioSession capability check through the connected port and compatible session mode | Apple documents supported routes and restrictions. XM6 support has not been demonstrated |
| Mobile Sony controls | Core Bluetooth if a supported service is found. ExternalAccessory for a supported, authorized MFi connection | No verified compatible public transport for this adapter |
| Cloud sync | Optional user-controlled preference synchronization | Deferred; macOS preferences use device-local UIDs |
| App-specific meeting detection | Per-app public API where it exposes an actual meeting lifecycle | Manual mode implemented. Validate integrations separately before automation |

Sources: [MenuBarExtra](https://developer.apple.com/documentation/swiftui/menubarextra), [SMAppService](https://developer.apple.com/documentation/servicemanagement/smappservice), [WidgetKit controls](https://developer.apple.com/documentation/widgetkit/controls-collection), [Audio Server plug-in](https://developer.apple.com/documentation/coreaudio/creating-an-audio-server-driver-plug-in), [AudioDriverKit sample](https://developer.apple.com/documentation/coreaudio/building-an-audio-server-plug-in-and-driver-extension), [AVAudioSession preferred input](https://developer.apple.com/documentation/avfaudio/avaudiosession/setpreferredinput(_:)), [High-quality Bluetooth recording](https://developer.apple.com/documentation/avfaudio/avaudiosession/categoryoptions-swift.struct/bluetoothhighqualityrecording), [ExternalAccessory](https://developer.apple.com/documentation/externalaccessory/).
