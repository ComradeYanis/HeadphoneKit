import MacAudio
import ServiceManagement
import SwiftUI

@MainActor
struct HeadphoneSettings: View {
    @Bindable var audio: AudioModel
    @State private var loginStatus = SMAppService.mainApp.status
    @State private var loginError: String?

    var body: some View {
        TabView {
            Form {
                Section("Stereo Protection") {
                    devicePicker("Preferred microphone", audio.separateInputs, $audio.preferences.preferredInputUID)
                    devicePicker("Fallback microphone", audio.separateInputs, $audio.preferences.fallbackInputUID)
                }
                Section("Meeting Mode") {
                    devicePicker("Meeting output", audio.outputs.filter(\.canSetDefaultOutput),
                                 $audio.preferences.meetingOutputUID)
                    devicePicker("Fallback output", audio.outputs.filter(\.canSetDefaultOutput),
                                 $audio.preferences.fallbackOutputUID)
                    Text("Ending Meeting Mode restores available routes that it changed and still controls.")
                        .font(.callout).foregroundStyle(.secondary)
                }
                Section("Startup") {
                    Toggle("Launch at login", isOn: Binding(
                        get: { loginStatus == .enabled || loginStatus == .requiresApproval },
                        set: { enabled in setLaunchAtLogin(enabled) }
                    ))
                    if loginStatus == .requiresApproval {
                        Button("Open Login Items", action: SMAppService.openSystemSettingsLoginItems)
                    }
                    if let loginError { Text(loginError).foregroundStyle(.orange) }
                }
            }
            .formStyle(.grouped)
            .tabItem { Label("Routing", systemImage: "arrow.triangle.branch") }

            Form {
                diagnosticDevice("Default microphone", uid: audio.snapshot?.defaultInputUID, input: true)
                diagnosticDevice("Default output", uid: audio.snapshot?.defaultOutputUID, input: false)
                Section("Status") {
                    LabeledContent("Protection", value: audio.protectionStatus)
                    if let lastChange = audio.lastChange {
                        LabeledContent("Last route change", value: lastChange.formatted())
                    }
                    Button("Refresh", action: audio.refresh)
                    if let message = audio.routingError ?? audio.observerError {
                        Text(message).foregroundStyle(.orange)
                    }
                    Text("Stream formats describe Core Audio endpoints. Bluetooth codec and listening quality require separate verification.")
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            .tabItem { Label("Diagnostics", systemImage: "waveform.path") }
        }
        .frame(width: 530, height: 470)
        .onAppear { loginStatus = SMAppService.mainApp.status }
    }

    private func devicePicker(_ title: String, _ devices: [MacAudioDevice],
                              _ selection: Binding<String?>) -> some View {
        Picker(title, selection: selection) {
            Text("Automatic").tag(nil as String?)
            if let uid = selection.wrappedValue, !devices.contains(where: { $0.uid == uid }) {
                Text("Saved device unavailable").tag(Optional(uid))
            }
            ForEach(devices) { Text($0.name).tag(Optional($0.uid)) }
        }
    }

    private func diagnosticDevice(_ title: String, uid: String?, input: Bool) -> some View {
        Section(title) {
            if let device = audio.snapshot?.devices.first(where: { $0.uid == uid }) {
                LabeledContent("Device", value: device.name)
                LabeledContent("Transport", value: device.transport.rawValue)
                LabeledContent("Channels", value: String(input ? device.inputChannels : device.outputChannels))
                if let rate = device.nominalSampleRate {
                    LabeledContent("Nominal sample rate", value: "\(rate.formatted()) Hz")
                }
                if let format = input ? device.inputFormat : device.outputFormat {
                    LabeledContent("Stream format", value: format)
                }
            } else {
                Text("No device reported").foregroundStyle(.secondary)
            }
        }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            loginError = nil
        } catch {
            loginError = error.localizedDescription
        }
        loginStatus = SMAppService.mainApp.status
    }
}
