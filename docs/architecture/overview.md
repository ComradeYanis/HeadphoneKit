# Architecture

| Layer | Target | Responsibility |
|---|---|---|
| Presentation and coordination | HeadphoneKit | SwiftUI MenuBarExtra and Settings, HAL listener lifecycle, preferences, manual meetings |
| Audio policy | RoutingPolicy | Deterministic selection, fallback and restore decisions for stable device UIDs |
| Audio infrastructure | MacAudio | HAL discovery, directional get/set and subscription lifecycle |
| Headphone control | SonyControl | Sony XM6 discovery and RFCOMM session, frame codec, state and events |

HeadphoneKit observes Core Audio changes on the main actor with coalescing. Core Audio provides the current default input and output independently. RoutingPolicy chooses a microphone using configured preferences, the current route, and candidates that advertise eligibility as a default. HeadphoneKit writes only when a policy requests a different target. It waits for Core Audio to report the target before displaying it as selected.

A direct microphone selection from the app pauses protection. Explicit direction changes take ownership from manual Meeting Mode. When Meeting Mode ends, the app conditionally restores the last overwritten routes if the previous UIDs remain available and the current UIDs still match what it requested. The app allows a short settling window for an in-flight route write while it is running. If the user force-quits the app or macOS completes a route write after the settling window, the system may retain that route. Input and output are separate HAL properties and can change independently.

SonyControl and MacAudio operate independently. PCM stays inside the macOS audio subsystem and the apps the user chooses. Persisted preferences contain routing mode and HAL UIDs and remain local. Meeting state and negotiated headphone state live in memory.
