# Routing and diagnostics

Use the menu bar headphones icon to select independent macOS defaults. The preferred microphone is set in **Settings → Routing**. Protection accepts eligible built-in and USB microphones so that it can avoid selecting Bluetooth or unclassified inputs automatically. “Prefer Mac microphone” and “Prefer wired microphone” prioritize their respective classes. “Keep selected microphone” requires a saved preferred device. Automatic selection can choose an eligible device without a saved preference. If a saved microphone disappears, the fallback or another eligible microphone may be used. If every eligible microphone disappears, the app reports that and leaves the choice to macOS.

To use a different input once, choose it in the menu. That action pauses protection. Use **Resume** to reapply your rule. Other apps may keep an explicit setting independently of the system default. During a meeting, confirm input and output within that app.

Set a preferred output for **Meeting Mode** or keep the system’s current output. Choose headphones directly if you are already in a call. The optional fallback output is used at meeting start when the preferred output and current output are unavailable. Changes made within another app can bypass the system default. Core Audio decides device failover during a running meeting.

The **Diagnostics** tab lists the currently observed routes. Use **Refresh** after a device change if the display doesn't update. Diagnostic format values are endpoint properties and do not establish an active codec or perceived stereo quality.

For Sony controls, first connect the XM6 normally through macOS. If the control channel is unavailable, check macOS Bluetooth permission for HeadphoneKit and try **Retry Sony controls**. Basic audio routing is available separately. Control commands are shown against reported Sony state. Allow a moment for the headset to report the result. Firmware and multipoint combinations need hardware testing.
