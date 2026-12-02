# Apple audio stack

## Public macOS routing APIs

The HAL provides distinct ordinary default input and output selectors. HeadphoneKit reads these selectors on the system object and sets only the requested direction. It leaves the separate system sound-effects output untouched. An application that explicitly opens a particular audio device can continue using that device. A successful HAL write is a request. HAL can update a property asynchronously, so the listener and the subsequent snapshot are the confirmation of the observed state. [Default input](https://developer.apple.com/documentation/coreaudio/kaudiohardwarepropertydefaultinputdevice) · [Default output](https://developer.apple.com/documentation/coreaudio/kaudiohardwarepropertydefaultoutputdevice) · [HAL writes](https://developer.apple.com/documentation/coreaudio/audioobjectsetpropertydata(_:_:_:_:_:_:))

| Area | Public interface | Implementation and verification |
|---|---|---|
| Device discovery | `kAudioHardwarePropertyDevices`, `kAudioObjectPropertyName` | Lists HAL audio devices. A device disappearing during enumeration is omitted when its properties can no longer be read. Mac execution pending. |
| Device identity | `kAudioDevicePropertyDeviceUID` | Preferences use UIDs. The setter resolves the UID to a current object ID on each request. A device moved to another USB port can present a different identity depending on its implementation. |
| Routing capabilities | `kAudioDevicePropertyStreamConfiguration`, `kAudioDevicePropertyDeviceCanBeDefaultDevice`, `AudioObjectIsPropertySettable` | Validates channel count, direction and capability before writing. The HAL setter remains authoritative. |
| Device and routing observation | `AudioObjectAddPropertyListenerBlock`, `AudioObjectRemovePropertyListenerBlock` | Subscribes to system default and topology events, plus available per-device properties. Refreshes subscriptions after topology changes. No continuous polling. |
| Diagnostics | `kAudioDevicePropertyTransportType`, `kAudioDevicePropertyNominalSampleRate`, `kAudioDevicePropertyStreams`, `kAudioStreamPropertyVirtualFormat` | Shows HAL transport type, nominal rate, channel counts and virtual stream format when reported. The virtual format describes the client-facing stream and does not identify an over-the-air codec or prove Bluetooth profile, wireless bandwidth or listening quality. |

[Core Audio](https://developer.apple.com/documentation/coreaudio) · [HAL reads](https://developer.apple.com/documentation/coreaudio/audioobjectgetpropertydata(_:_:_:_:_:_:)) · [HAL listeners](https://developer.apple.com/documentation/coreaudio/audioobjectaddpropertylistenerblock(_:_:_:_:)) · [Device UID](https://developer.apple.com/documentation/coreaudio/kaudiodevicepropertydeviceuid) · [USB UID details](https://developer.apple.com/documentation/technotes/tn3190-usb-audio-device-design-considerations) · [Virtual stream format](https://developer.apple.com/documentation/coreaudio/kaudiostreampropertyvirtualformat)

The documented macOS minimum for HAL reads and writes is 10.4 and for block listeners is 10.7. The application targets macOS 15. These API availability dates do not establish full compatibility with an earlier deployment target.

## Bluetooth call routing

Apple documents that using a Bluetooth headset's built-in microphone can reduce playback quality while the microphone is in use. For the first implementation, the user selects the headset as default output and a separate microphone as default input. Apps that follow the system default can use those routes. Apps with explicit device settings should select the separate microphone in their own audio preferences. Apple also identifies the Sound pane as a potential microphone user, so close it during controlled listening tests. The behavior of a specific app, firmware and Mac combination still needs hardware verification. [Apple Bluetooth sound quality guidance](https://support.apple.com/en-us/102217)

## Virtual devices and mobile

Apple publishes an Audio Server Driver Plug-in sample that exposes a virtual audio device. Its sample installation writes a driver into the system-wide HAL directory and calls for a reboot. A virtual microphone would introduce recording, timing, permission and installation work before it can help with app compatibility. AudioDriverKit has a separate driver deployment and entitlement model. Core Audio aggregate devices combine existing streams and do not guarantee that an arbitrary meeting app will select or follow a route. These approaches are deferred until there is a measured case for them. [Audio Server Driver Plug-in](https://developer.apple.com/documentation/coreaudio/creating-an-audio-server-driver-plug-in) · [AudioDriverKit](https://developer.apple.com/documentation/audiodriverkit) · [Core Audio aggregate devices](https://developer.apple.com/documentation/coreaudio/audiohardwareaggregatedevice)

On iOS and iPadOS, `AVAudioSession` exposes options for an application's audio session, including preferred input and route information. Plan a mobile companion around documented per-app behavior. System-wide routing control and end-to-end LE Audio or LC3 behavior remain unverified. [AVAudioSession](https://developer.apple.com/documentation/avfaudio/avaudiosession)
