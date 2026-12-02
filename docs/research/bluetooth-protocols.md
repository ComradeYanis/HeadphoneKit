# Bluetooth profiles, transports, and codecs

| Technology | Purpose | HeadphoneKit scope |
|---|---|---|
| Classic Bluetooth, also called BR/EDR | Underlying radio technology for standard Classic Audio and Sony's vendor RFCOMM connection. | macOS owns pairing and connection setup. HeadphoneKit opens the control channel of an already connected device using public IOBluetooth. |
| SDP and RFCOMM | Service metadata tells a client where to open the serial-style vendor control connection. | SDP discovery and asynchronous RFCOMM transport for Sony MDR. No fixed channel, audio stream capture, or changes to the macOS Bluetooth stack. |
| A2DP | High-quality audio distribution from source to sink. | HeadphoneKit selects the independent macOS playback endpoint through Core Audio. Actual codec and active profile require observation beyond nominal format. |
| AVRCP | Remote playback and media control. | macOS and the headset handle media controls. HeadphoneKit's ANC and battery queries use Sony MDR rather than a media control profile. |
| HFP and HSP | Classic hands-free voice connections that can carry microphone and playback audio. | Avoid requesting the headset microphone through the default input policy. A meeting app with a device override can still use it. |
| SBC, AAC, LDAC | Sony documents these as XM6 Classic A2DP music codecs. | Availability on the headset alone does not establish what the Mac negotiates. The app offers no codec switching. |
| LE Audio and LC3 | LE Audio uses isochronous channels and the LC3 codec. Sony lists LC3 for the XM6 in its supported LE Audio mode. | End-to-end validation on the target Mac depends on OS, radios, firmware and device mode. LC3 operation and simultaneous high-quality playback and recording remain unverified. |
| Core Bluetooth and GATT | Public APIs for Bluetooth data services on supported Apple platforms. | The public CoreBluetooth authorization status informs macOS permission messaging. A future mobile adapter requires a verified accessible control endpoint and separate audio-session research. |

[Bluetooth SIG profile specifications](https://www.bluetooth.com/specifications/specs/) · [LE Audio specification list](https://www.bluetooth.com/learn-about-bluetooth/feature-enhancements/le-audio/le-audio-specifications/) · [Sony XM6 supported codecs](https://helpguide.sony.net/mdr/2984/v1/en/contents/TP1001856790.html) · [Sony XM6 LE Audio pairing](https://helpguide.sony.net/mdr/2984/v1/en/contents/TP1001872731.html) · [Apple IOBluetooth](https://developer.apple.com/documentation/iobluetooth) · [Apple Core Bluetooth](https://developer.apple.com/documentation/corebluetooth)
