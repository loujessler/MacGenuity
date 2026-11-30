//
//  ConfigurableDevice.swift
//  MacGenuity
//
//  Unified representation of any device that can appear in the Settings
//  sidebar — either a HID-discovered device (mouse, headset) or a
//  CoreAudio-discovered microphone. UI binds to this single type so the
//  list can mix sources without juggling two parallel collections.
//

import Foundation

enum ConfigurableDevice: Identifiable, Hashable {
    case hid(DeviceFingerprint, hasteID: Data? = nil)
    case microphone(MicrophoneInfo)

    var id: String {
        switch self {
        case .hid(let fp, let hasteID):
            return hasteID.map { "haste:" + $0.base64EncodedString() } ?? "hid:" + fp.attachmentKey
        case .microphone(let m): return m.uid.isEmpty ? "audio-id:\(m.id)" : "mic:" + m.uid
        }
    }

    // The inner payloads (`DeviceFingerprint`, `MicrophoneInfo`) don't
    // conform to `Hashable` — `id` already uniquely identifies a device,
    // so route equality/hashing through it.
    static func == (lhs: ConfigurableDevice, rhs: ConfigurableDevice) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    var displayName: String {
        switch self {
        case .hid(let fp, _):
            return fp.product.isEmpty ? String(localized: "Unnamed HyperX") : fp.product
        case .microphone(let m):
            return m.displayName
        }
    }

    /// SF Symbol name used in the sidebar.
    var iconName: String {
        switch category {
        case .microphone: return "mic"
        case .headset: return "headphones"
        case .mouse: return "computermouse"
        case .other: return "cable.connector"
        }
    }

    var category: Category {
        switch self {
        case .hid(let fp, _):
            let name = fp.lowercaseProduct
            if name.contains("cast") || name.contains("mic") { return .microphone }
            if name.contains("cloud") || name.contains("headset") { return .headset }
            if name.contains("pulsefire mat") || name.contains("mouse pad") { return .other }
            return name.contains("pulsefire") || name.contains("mouse") ? .mouse : .other
        case .microphone:
            return .microphone
        }
    }

    enum Category: String, CaseIterable {
        case mouse, microphone, headset, other

        var title: String {
            switch self {
            case .mouse:      return String(localized: "Mice")
            case .microphone: return String(localized: "Microphones")
            case .headset:    return String(localized: "Headsets")
            case .other:      return String(localized: "Other")
            }
        }
    }
}
