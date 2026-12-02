# Reference projects

Source review used the revisions below. Capabilities reflect maintainers' documentation and reported testing.

| Project | Findings | Role in HeadphoneKit |
|---|---|---|
| [XM6 Control at fcebe59](https://github.com/ruimartins23/xm6-control/tree/fcebe59ce0d2754b3c2235935a020aaa25627021) | Native macOS SwiftUI and modular IOBluetooth/RFCOMM transport. Maintainer reports live XM6 firmware 3.x coverage. | Primary reference for the control session and initial command set. |
| [Open Sound Connect at 798c172](https://github.com/rolottr/open-sound-connect/tree/798c17205c82f507ac217244cc083f1fc3213b12) | macOS source repository covers Sony generations through XM6 and WH-1000XX. Signed desktop builds are offered separately. Its macOS source includes capability discovery, scenes, and a `0x19` XM6 noise state. | Reference for optional features and RFCOMM behavior. |
| [SonyBridge at d0ecd56](https://github.com/AmitRajput-Dev/SonyBridge/tree/d0ecd561ebf6f1cb87ffbf29528107b2221724d5) | Cross-platform C++ Sony implementation, with native macOS UI. XM6-specific tests cover `0x19` readback and ten-band EQ. | Cross-check for XM6 read and write dialects and test vectors. |
| [HeadBridge at e2b9ff3](https://github.com/herenickname/HeadBridge/tree/e2b9ff3547f2f1dbd9a0dcaff76092959857efeb) | Native provider-based app with system routing, Bowers & Wilkins, older Sony MDR, and OPPO support. Its README marks Sony MDR V2 as pending. | Design comparison for future adapters and system integrations. |
| [SonyHeadphonesClient at 40f6d29](https://github.com/mos9527/SonyHeadphonesClient/tree/40f6d291f6c746e25096fd2a8fbd03302966ac1c) | Cross-platform MDR library and application. Its XM6 matrix tracks model-specific features and firmware behavior. | Research for future commands and firmware comparison. |
| [Gadgetbridge at e550703](https://codeberg.org/Freeyourgadget/Gadgetbridge/src/commit/e5507037086e5dd7388a47f731f8ed80f03a1823) | Android device integration covering multiple Sony models. Feature support depends on the coordinator and device. | Protocol cross-reference. |

An independent Swift package keeps the manufacturer-independent routing policy usable without a Sony transport and makes it possible to test routing and the Sony codec separately. The initial Sony implementation uses a small MIT-attributed adaptation focused on battery and noise control. A broader native port would require evaluating the compatibility, licensing and test costs of each added feature. [Dependency licenses](dependency-licenses.md)
