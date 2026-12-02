# Sony WH-1000XM6 protocol

Sony documents the headset's noise cancellation and Ambient Sound Mode, including the NC/AMB hardware button. The vendor control wire format comes from upstream source and published headset captures. This repository has replayed capture-derived payloads in unit tests. Direct testing on a WH-1000XM6 is pending. [Sony help guide](https://helpguide.sony.net/mdr/2984/v1/en/contents/TP1001856861.html)

## Connection

HeadphoneKit looks for an already paired, connected Bluetooth device whose name contains `WH-1000XM6`. It checks cached service discovery records and then runs an SDP query if necessary. The MDR V2 service `956C7B26-D49A-4BA8-B03F-B17D393CB6E2` is preferred, with the legacy MDR service `96CC203E-5068-46AD-B32D-E316F5E069BA` as fallback. The SDP record supplies the RFCOMM channel. Pairing and the audio connection remain managed by macOS. A device connect notification, wake event, or user retry can start discovery again. Transient failures get two bounded reconnection attempts. [XM6 Control transport at fcebe59](https://github.com/ruimartins23/xm6-control/blob/fcebe59ce0d2754b3c2235935a020aaa25627021/Sources/SonyHeadphonesKit/Bluetooth/RFCOMMConnection.swift) · [Apple IOBluetooth](https://developer.apple.com/documentation/iobluetooth)

A session starts by sending `00 00` within a command frame. The controller requires the matching alternating acknowledgement and an eight-byte reply beginning with `01` before issuing state requests. Each frame has delimiters `3e` and `3c`, an escaped body, an alternating sequence bit, a four-byte big-endian payload length, and an eight-bit additive checksum. The decoder bounds its buffer and resynchronizes on a fresh start marker. A timed-out acknowledgement abandons the session so a late response from that channel cannot advance a new command. [XM6 Control framing](https://github.com/ruimartins23/xm6-control/blob/fcebe59ce0d2754b3c2235935a020aaa25627021/Sources/SonyHeadphonesKit/Protocol/SonyMessage.swift) · [XM6 Control session](https://github.com/ruimartins23/xm6-control/blob/fcebe59ce0d2754b3c2235935a020aaa25627021/Sources/SonyHeadphonesKit/HeadphonesController.swift)

## State and controls

| Feature | Evidence used by the adapter |
|---|---|
| Battery and charging | Request `22 00`, single-battery reply `23 00 <level> <charging>`, and notification `25 00 <level> <charging>`. The decoder bounds levels to 0–100. |
| XM6 noise state | Firmware 3.1.5 answers `66 19` with a nine-byte `67 19` reply and emits `69 19` notifications when the physical NC/AMB button is pressed. |
| Noise mode and level changes | Firmware 3.1.5 accepts a `68 17` write followed by a `66 19` read. The adapter retains the last reported voice-focus value, bounds ambient level to 0–20, and updates displayed state from verified replies and notifications. |
| Other reported firmware layout | XM6 Control queries `66 15` and `66 17`. HeadphoneKit falls back to `66 15` if the first request yields no state. It accepts known `15` and `17` layouts with the valid response marker and prioritizes `19` when reported. |
| Unsupported and unknown variants | The all-zero response to `66 17` on firmware 3.1.5 is rejected. Wind reduction, auto ambient, adaptive sensitivity, EQ, multipoint, and other features have no controls in this build. |

[Published firmware 3.1.5 capture details](https://github.com/marconvcm/sony-device-center/issues/74) · [SonyBridge tests at d0ecd56](https://github.com/AmitRajput-Dev/SonyBridge/blob/d0ecd561ebf6f1cb87ffbf29528107b2221724d5/Client/tests/HeadphonesProtocolTests.cpp) · [XM6 Control payloads](https://github.com/ruimartins23/xm6-control/blob/fcebe59ce0d2754b3c2235935a020aaa25627021/Sources/SonyHeadphonesKit/Protocol/Commands.swift)

On a Mac, validate the app against a real XM6 with the exact firmware recorded. Check initial state, each mode, ambient range, hardware-button synchronization, reconnect, multipoint with the Sony phone application active, and sleep/wake. In particular, confirm the `68 17` write leaves adaptive ambient preferences intact on the firmware under test. System microphone and output controls run independently of the Sony control session.
