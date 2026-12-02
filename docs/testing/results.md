# Source alpha validation report

| Check | Result |
|---|---|
| Swift 6.0.3 on x86_64 Linux | Build and test pass. 16 XCTest cases, zero failures |
| Portable routing tests | 9 cases covering eligibility, preferred and fallback routes, protection pause, output selection, preference serialization and guarded restoration |
| Portable Sony protocol tests | 7 cases covering verified frames and noise/battery messages, streaming, size limits, bad checksums and malformed frames |
| Swift syntax for macOS-target files | Pass using the Swift frontend parser targeting arm64 macOS 15 |
| Packaging preparation | Bash syntax and help pass; Linux host rejected as expected; Info.plist and workflow structure checked |
| Real macOS SDK build and native test run | Pending |
| App bundle signing, install and UI launch | Pending |
| WH-1000XM6 and meeting-client test matrix | Pending |
| Security review | Source-level controls and risks documented. Runtime permissions and release assessment pending |

The Linux build compiles the portable routing and Sony protocol modules. The Swift frontend parse covers syntax without importing or linking macOS frameworks. Physical audio validation includes controlled listening and the meeting client's effective microphone selection. See [macOS validation](macos-validation.md).
