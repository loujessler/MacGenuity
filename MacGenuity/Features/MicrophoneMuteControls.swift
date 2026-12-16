import SwiftUI

struct MicrophoneMuteControls: View {
    let microphone: MicrophoneInfo
    @ObservedObject var viewModel: DeviceViewModel

    var body: some View {
        HStack(spacing: 8) {
            Text(microphone.muteStatus ?? String(localized: "Mute unavailable"))
                .font(.caption).foregroundStyle(DeviceTheme.caption)
            if microphone.needsSystemUnmute && microphone.canSetMute {
                Button("Unmute in macOS") {
                    Task { await viewModel.applyMicrophoneMute(.system(false), for: microphone) }
                }
                .controlSize(.small)
                .help("Unmute this input for apps that are using it, including active calls.")
            } else if microphone.canToggleMute, let muted = microphone.controlMuteState {
                Toggle("\(microphone.displayName) live input", isOn: Binding(
                    get: { !muted },
                    set: { live in
                        let action: MicrophoneMuteAction = microphone.isSoloCast ? .soloCastHardware(!live) : .system(!live)
                        Task { await viewModel.applyMicrophoneMute(action, for: microphone) }
                    }
                ))
                .labelsHidden().toggleStyle(.switch).controlSize(.small)
                .help(muted ? "Unmute microphone" : "Mute microphone")
            }
        }
        .task(id: "\(microphone.id):\(microphone.uid):\(microphone.hardwareMuted != nil)") {
            await viewModel.observeSoloCastMute(for: microphone)
        }
    }
}
