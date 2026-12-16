import Foundation

/// Serializes synchronous CoreAudio and USB calls away from AppKit.
actor MicrophoneIO {
    struct Snapshot {
        let revision: UInt64
        let devices: [MicrophoneInfo]
    }

    private let service: AudioService
    private var revision: UInt64 = 0

    init(_ service: AudioService) { self.service = service }

    func snapshot() -> Snapshot {
        revision &+= 1
        return Snapshot(revision: revision, devices: service.connectedMicrophones())
    }

    func hardwareMute(for uid: String) -> Bool? { service.soloCastHardwareMute(for: uid) }

    func applyMute(_ action: MicrophoneMuteAction, for mic: MicrophoneInfo) -> (Bool?, Snapshot) {
        let before = snapshot()
        guard let current = before.devices.first(where: { $0.id == mic.id && $0.uid == mic.uid }),
              current.allows(action) else { return (nil, before) }
        let accepted = service.applyMicrophoneMute(action, for: current)
        return (accepted, snapshot())
    }

    func setVolume(_ scalar: Float, for mic: MicrophoneInfo) -> (Bool, Snapshot) {
        let written = service.setMicrophoneVolume(scalar, for: mic)
        return (written, snapshot())
    }
}
