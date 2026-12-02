import AppKit
import SonyControl
import SwiftUI

@main @MainActor
struct HeadphoneKitApp: App {
    @NSApplicationDelegateAdaptor(HeadphoneKitDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra("HeadphoneKit", systemImage: "headphones") {
            HeadphoneMenu(audio: delegate.audio, sony: delegate.sony)
        }
        .menuBarExtraStyle(.window)

        Settings {
            HeadphoneSettings(audio: delegate.audio)
        }
    }
}

@MainActor
final class HeadphoneKitDelegate: NSObject, NSApplicationDelegate {
    let audio = AudioModel()
    let sony = SonyController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        audio.start()
        sony.start()
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(workspaceDidWake(_:)), name: NSWorkspace.didWakeNotification, object: nil
        )
    }

    @objc private func workspaceDidWake(_ notification: Notification) {
        audio.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        if audio.inMeeting { audio.toggleMeeting() }
        audio.stop()
        sony.stop()
    }
}
