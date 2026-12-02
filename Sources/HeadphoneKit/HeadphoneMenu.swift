import AppKit
import MacAudio
import RoutingPolicy
import SonyControl
import SwiftUI

@MainActor
struct HeadphoneMenu: View {
    let audio: AudioModel
    let sony: SonyController
    @State private var ambientDraft: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("HeadphoneKit", systemImage: "headphones")
                    .font(.headline)
                Spacer()
                SettingsLink {
                    Image(systemName: "gearshape")
                        .accessibilityLabel("Settings")
                }
            }

            if showsSonyControls {
                sonyControls
                Divider()
            }
            routingControls

            if let message = audio.routingError ?? audio.observerError {
                Label(message, systemImage: "exclamationmark.circle")
                    .font(.callout)
                    .foregroundStyle(.orange)
            }

            Divider()
            HStack {
                Button("Refresh audio", action: audio.refresh)
                Spacer()
                Button("Quit") { NSApplication.shared.terminate(nil) }
                    .keyboardShortcut("q")
            }
        }
        .padding(16)
        .frame(width: 365)
        .onChange(of: sony.status) { _, _ in ambientDraft = nil }
        .onChange(of: sony.noise?.mode) { _, _ in ambientDraft = nil }
    }

    private var showsSonyControls: Bool {
        switch sony.status {
        case .idle, .searching, .disconnected:
            return false
        case .connecting, .connected, .unavailable:
            return true
        }
    }

    private var sonyControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            if sony.status == .connecting || sony.status == .connected {
                HStack {
                    Text("Sony WH-1000XM6").font(.headline)
                    Spacer()
                    if let battery = sony.battery {
                        Label("\(battery.percent)%", systemImage: battery.charging ? "battery.100percent.bolt" : "battery.75percent")
                            .monospacedDigit()
                            .accessibilityLabel(battery.charging ? "Battery, charging" : "Battery")
                            .accessibilityValue("\(battery.percent) percent")
                    }
                }
            }

            switch sony.status {
            case .idle, .searching, .disconnected:
                EmptyView()
            case .connecting:
                Text("Connecting to headphone controls…").foregroundStyle(.secondary)
            case .connected:
                if let noise = sony.noise {
                    Picker("Noise control", selection: Binding(
                        get: { sony.noise?.mode ?? noise.mode },
                        set: { sony.setMode($0) }
                    )) {
                        Text("ANC").tag(SonyNoiseMode.anc)
                        Text("Ambient").tag(SonyNoiseMode.ambient)
                        Text("Off").tag(SonyNoiseMode.off)
                    }
                    .pickerStyle(.segmented)
                    if noise.mode == .ambient {
                        HStack {
                            Slider(value: Binding(
                                get: { ambientDraft ?? Double(noise.ambientLevel) },
                                set: { ambientDraft = $0 }
                            ), in: 0...20, step: 1) {
                                Text("Ambient level")
                            }
                            Text("\(Int(ambientDraft ?? Double(noise.ambientLevel)))")
                                .monospacedDigit().accessibilityHidden(true)
                            Button("Apply") {
                                guard let ambientDraft else { return }
                                sony.setAmbientLevel(Int(ambientDraft))
                                self.ambientDraft = nil
                            }
                            .disabled(ambientDraft == nil)
                        }
                    }
                } else {
                    Text("Connected. Waiting for noise control state…").foregroundStyle(.secondary)
                }
            case .unavailable(let note):
                Text(note).foregroundStyle(.secondary)
                Button("Retry Sony controls", action: sony.retry)
            }

            if let message = sony.controlMessage {
                Text(message).foregroundStyle(.secondary)
            }
        }
        .font(.callout)
    }

    private var routingControls: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("System audio").font(.headline)
            routeMenu("Output", devices: audio.outputs.filter(\.canSetDefaultOutput),
                      currentUID: audio.snapshot?.defaultOutputUID, select: audio.selectOutput)
            routeMenu("Microphone", devices: audio.inputs.filter(\.canSetDefaultInput),
                      currentUID: audio.snapshot?.defaultInputUID, select: audio.selectInput)

            Picker("Stereo Protection", selection: Binding(
                get: { audio.preferences.mode },
                set: { audio.preferences.mode = $0 }
            )) {
                ForEach(ProtectionMode.allCases, id: \.self) { Text($0.title).tag($0) }
            }

            HStack {
                Text(audio.protectionStatus).font(.callout).foregroundStyle(.secondary)
                Spacer()
                if audio.preferences.mode != .disabled || audio.inMeeting {
                    Button(audio.isPaused ? "Resume" : "Pause", action: audio.togglePause)
                }
            }

            Button(audio.inMeeting ? "End Meeting Mode" : "Start Meeting Mode", action: audio.toggleMeeting)
                .buttonStyle(.borderedProminent)
            .disabled(audio.isRestoring)
            Text("For calls, choose System Default or the separate microphone in your meeting app.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private func routeMenu(_ title: String, devices: [MacAudioDevice],
                           currentUID: String?, select: @escaping (String) -> Void) -> some View {
        Picker(title, selection: Binding(
            get: { currentUID },
            set: { if let uid = $0 { select(uid) } }
        )) {
            if !devices.contains(where: { $0.uid == currentUID }) {
                Text("Current device unavailable").tag(currentUID)
            }
            ForEach(devices) { device in
                Text(device.name).tag(Optional(device.uid))
            }
        }
        .disabled(devices.isEmpty)
    }
}
