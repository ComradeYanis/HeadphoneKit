# ADR 0001 · Separate audio routing and manufacturer control

Status: accepted for source alpha.

Build a native SwiftUI app around Core Audio HAL defaults for playback and capture. Use the separate Sony module for control-plane data via IOBluetooth; base its known XM6 command vocabulary on the pinned upstream source and preserve its notice. The primary workflow must run with any eligible output and separate microphone even when there is no manufacturer adapter.

A Sony-focused extension would inherit a broader application surface than needed to test independent audio routing. This project includes a small protocol implementation and zero fetched Swift package dependencies. The minimum deployment target is macOS 15 as proposed. Supporting macOS 14 requires a deployment-target and hardware check. A native macOS build is required before distribution.
