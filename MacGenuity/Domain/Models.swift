//
//  Models.swift
//  MacGenuity
//
//  Pure value types describing devices and commands.
//  No IOKit / CoreAudio / SwiftUI dependencies — these models are
//  consumed by both Infrastructure (parsers) and Features (UI).
//

import Foundation

struct MouseInfo: Equatable {
    let name: String
    let firmware: String
    let vendorID: Int
    let productID: Int
    var pairedMouseFirmware: String?

    var displayName: String {
        name.isEmpty ? String(localized: "HyperX mouse") : name
    }
}

struct BatteryState: Equatable {
    let percent: Int
    let isCharging: Bool

    var accessibilityLabel: String {
        isCharging ? String(localized: "Battery \(percent)%, charging") : String(localized: "Battery \(percent)%")
    }

    var symbol: String {
        if isCharging { return "battery.100.bolt" }
        switch percent {
        case 75...: return "battery.100"
        case 50..<75: return "battery.75"
        case 25..<50: return "battery.50"
        case 10..<25: return "battery.25"
        default: return "battery.0"
        }
    }
}

enum WheelColour: Equatable {
    case off
    case single(RGBColor)
    case multicolour

    init(_ colour: RGBColor) {
        self = (colour.red == 0 && colour.green == 0 && colour.blue == 0) ? .off : .single(colour)
    }
}

enum MicrophoneMuteAction: Equatable {
    case system(Bool)
    case soloCastHardware(Bool)
}

struct MicrophoneInfo: Identifiable, Equatable {
    let id: UInt32
    let name: String
    let manufacturer: String
    let uid: String
    let sampleRate: Double?
    let inputStreamCount: Int
    let volumePercent: Int?
    var isMuted: Bool?  // System input mute reported by CoreAudio.
    let isDefaultInput: Bool
    var canSetMute: Bool = false
    var canSetVolume: Bool = false
    var hardwareMuted: Bool? = nil

    var displayName: String {
        name.isEmpty ? String(localized: "HyperX microphone") : name
    }

    var isSoloCast: Bool {
        name.localizedCaseInsensitiveContains("solocast") || uid.localizedCaseInsensitiveContains("solocast")
    }

    var needsSystemUnmute: Bool { isSoloCast && isMuted == true }

    var controlMuteState: Bool? { isSoloCast ? hardwareMuted : isMuted }

    var canToggleMute: Bool {
        controlMuteState != nil && (isSoloCast ? !needsSystemUnmute : canSetMute)
    }

    var muteStatus: String? {
        if needsSystemUnmute { return String(localized: "macOS muted") }
        guard let muted = controlMuteState else { return isSoloCast ? String(localized: "Touch sensor") : nil }
        return muted ? String(localized: "Muted") : (isSoloCast ? String(localized: "Mic on") : String(localized: "Live"))
    }

    func allows(_ action: MicrophoneMuteAction) -> Bool {
        switch action {
        case .soloCastHardware:
            return isSoloCast && canToggleMute
        case .system(let muted) where isSoloCast:
            return !muted && needsSystemUnmute && canSetMute
        case .system:
            return canToggleMute
        }
    }

    var isQuadCast2S: Bool {
        let normalized = displayName
            .lowercased()
            .replacingOccurrences(of: "-", with: " ")
        return normalized.contains("quadcast 2 s")
            || normalized.contains("quadcast 2s")
    }

    var isCastFamily: Bool {
        let normalized = displayName.lowercased()
        return normalized.contains("quadcast")
            || normalized.contains("duocast")
            || normalized.contains("solocast")
    }
}

enum QuadCast2SLightingMode: String, Codable, Equatable {
    case staticColor
    case hostEffect
    case autonomous

    var title: String {
        switch self {
        case .staticColor: return String(localized: "Static colour")
        case .hostEffect:  return String(localized: "MacGenuity effect")
        case .autonomous:  return String(localized: "Device animation")
        }
    }
}

struct QuadCast2SLightingPreference: Codable, Equatable {
    var mode: QuadCast2SLightingMode
    var configuration: QuadCast2SEffectConfiguration

    var color: RGBColor {
        get { configuration.palette.first ?? PresetColor.purple.rgb }
        set {
            if configuration.palette.isEmpty {
                configuration.palette = [newValue.clamped()]
            } else {
                configuration.palette[0] = newValue.clamped()
            }
        }
    }

    var brightness: Int {
        get { configuration.brightness }
        set { configuration.brightness = max(0, min(100, newValue)) }
    }

    init(
        mode: QuadCast2SLightingMode,
        configuration: QuadCast2SEffectConfiguration
    ) {
        self.mode = mode
        self.configuration = configuration.normalized()
    }

    /// Source-compatible initializer and migration target for the original
    /// solid-colour-only preference format.
    init(mode: QuadCast2SLightingMode, color: RGBColor, brightness: Int) {
        var configuration = QuadCast2SEffectConfiguration.default
        let safeColor = color.clamped()
        configuration.kind = .solid
        configuration.palette[0] = safeColor
        configuration.brightness = max(0, min(100, brightness))
        configuration.customColors = Array(
            repeating: safeColor,
            count: QuadCast2SEffectConfiguration.customLampCount
        )
        configuration.customFrames = [configuration.customColors]
        self.init(mode: mode, configuration: configuration)
    }

    static let `default` = QuadCast2SLightingPreference(
        mode: .autonomous,
        configuration: .default
    )

    private enum CodingKeys: String, CodingKey {
        case mode, configuration
        // v1 keys
        case color, brightness
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let mode = try container.decodeIfPresent(
            QuadCast2SLightingMode.self,
            forKey: .mode
        ) ?? .autonomous
        if let configuration = try container.decodeIfPresent(
            QuadCast2SEffectConfiguration.self,
            forKey: .configuration
        ) {
            self.init(mode: mode, configuration: configuration)
        } else {
            self.init(
                mode: mode,
                color: try container.decodeIfPresent(RGBColor.self, forKey: .color)
                    ?? PresetColor.purple.rgb,
                brightness: try container.decodeIfPresent(Int.self, forKey: .brightness)
                    ?? 100
            )
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(mode, forKey: .mode)
        try container.encode(configuration.normalized(), forKey: .configuration)
    }
}

struct QuadCast2SHardwareState: Equatable {
    let isConnected: Bool
    let hasLightingInterface: Bool
    let isAnimating: Bool
    let lampCount: Int?
    let maximumFramesPerSecond: Double?
    let lightingMode: QuadCast2SLightingMode?
    let errorMessage: String?

    static let disconnected = QuadCast2SHardwareState(
        isConnected: false,
        hasLightingInterface: false,
        isAnimating: false,
        lampCount: nil,
        maximumFramesPerSecond: nil,
        lightingMode: nil,
        errorMessage: nil
    )

}

struct RGBColor: Equatable, Codable, Hashable {
    let red: Int
    let green: Int
    let blue: Int

    func clamped() -> RGBColor {
        RGBColor(
            red: min(255, max(0, red)),
            green: min(255, max(0, green)),
            blue: min(255, max(0, blue))
        )
    }

    var hexString: String {
        String(format: "%02X%02X%02X",
               max(0, min(255, red)),
               max(0, min(255, green)),
               max(0, min(255, blue)))
    }

    static func parseHex(_ text: String) -> RGBColor? {
        var trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("#") { trimmed.removeFirst() }
        guard trimmed.count == 6 || trimmed.count == 3,
              trimmed.allSatisfy({ $0.isASCII && $0.isHexDigit }) else { return nil }
        if trimmed.count == 3 {
            // expand "abc" → "aabbcc"
            trimmed = trimmed.map { "\($0)\($0)" }.joined()
        }
        guard let packed = UInt32(trimmed, radix: 16) else { return nil }
        return RGBColor(
            red:   Int((packed >> 16) & 0xFF),
            green: Int((packed >> 8) & 0xFF),
            blue:  Int(packed & 0xFF)
        )
    }
}

enum PresetColor: String, CaseIterable, Identifiable {
    case red, blue, yellow, green, white, purple, cyan, orange

    var id: String { rawValue }

    var title: String {
        switch self {
        case .red:    return String(localized: "Red")
        case .blue:   return String(localized: "Blue")
        case .yellow: return String(localized: "Yellow")
        case .green:  return String(localized: "Green")
        case .white:  return String(localized: "White")
        case .purple: return String(localized: "Purple")
        case .cyan:   return String(localized: "Cyan")
        case .orange: return String(localized: "Orange")
        }
    }

    var rgb: RGBColor {
        switch self {
        case .red:    return RGBColor(red: 255, green: 0,   blue: 0)
        case .blue:   return RGBColor(red: 0,   green: 90,  blue: 255)
        case .yellow: return RGBColor(red: 255, green: 220, blue: 0)
        case .green:  return RGBColor(red: 0,   green: 220, blue: 70)
        case .white:  return RGBColor(red: 255, green: 255, blue: 255)
        case .purple: return RGBColor(red: 170, green: 70,  blue: 255)
        case .cyan:   return RGBColor(red: 0,   green: 220, blue: 255)
        case .orange: return RGBColor(red: 255, green: 120, blue: 0)
        }
    }
}

enum LEDTarget: Int, CaseIterable, Identifiable, Codable {
    case logo = 0x00
    case scrollWheel = 0x10
    case both = 0x20

    var id: Int { rawValue }
    var title: String {
        switch self {
        case .logo:        return String(localized: "Logo")
        case .scrollWheel: return String(localized: "Wheel")
        case .both:        return String(localized: "Both")
        }
    }
}

/// Persisted effect IDs; only the generic profile uses these directly in D2.
enum LEDEffect: Int, CaseIterable, Identifiable, Codable {
    /// Confirmed by NGENUITY pcap: `D2 00 00 08 RGB RGB 64 00`.
    case staticColor = 0x00
    case spectrumAlt = 0x10   // experimental
    case spectrum    = 0x12   // experimental
    case breathing   = 0x20   // experimental
    case triggerFade = 0x30   // experimental

    var id: Int { rawValue }
    var name: String {
        switch self {
        case .staticColor: return String(localized: "Static")
        case .spectrumAlt: return String(localized: "Spectrum alt")
        case .spectrum:    return String(localized: "Spectrum")
        case .breathing:   return String(localized: "Breathing")
        case .triggerFade: return String(localized: "Trigger fade")
        }
    }
    var title: String { isVerified ? name : String(localized: "\(name) (experimental)") }
    /// Whether this effect is confirmed against captured NGENUITY traffic.
    var isVerified: Bool { self == .staticColor }

    /// Speed has no effect for static colour — animations need it.
    var usesSpeed: Bool { self != .staticColor }
}

/// Higher-level mode used by the UI. Decouples user intent ("I want a steady
/// colour") from the raw protocol byte, and makes capability gating explicit.
enum LEDMode: String, CaseIterable, Identifiable, Codable {
    case off
    case `static`
    case experimental

    var id: String { rawValue }
    var title: String {
        switch self {
        case .off:          return String(localized: "Off")
        case .static:       return String(localized: "Static")
        case .experimental: return String(localized: "Experimental")
        }
    }
}

/// Authorization state for HID input monitoring.
enum HIDAccessState: Equatable {
    case granted
    case denied
    case unknown
}

// MARK: - Button assignments

/// Physical mouse buttons in the order NGenuity2 expects on byte index 1
/// of the `0xD4` packet. Values are the wire bytes — don't reorder.
///
/// Protocol reference: santeri3700/hyperx_pulsefire_dart_reverse_engineering
/// /protocol/index.md#set-button-assignment
enum PhysicalButton: Int, CaseIterable, Identifiable, Codable {
    case left        = 0x00
    case right       = 0x01
    case middle      = 0x02
    case sideForward = 0x03
    case sideBack    = 0x04
    case dpiToggle   = 0x05

    var id: Int { rawValue }
    var title: String {
        switch self {
        case .left:        return String(localized: "Left click")
        case .right:       return String(localized: "Right click")
        case .middle:      return String(localized: "Middle click")
        case .sideForward: return String(localized: "Side forward")
        case .sideBack:    return String(localized: "Side back")
        case .dpiToggle:   return String(localized: "DPI toggle")
        }
    }

    var iconName: String {
        switch self {
        case .left:        return "cursorarrow.click"
        case .right:       return "cursorarrow.click.2"
        case .middle:      return "circle.dotted"
        case .sideForward: return "arrow.forward.circle"
        case .sideBack:    return "arrow.backward.circle"
        case .dpiToggle:   return "scope"
        }
    }

    /// Buttons NGenuity allows the user to remap. Left/Right are excluded
    /// because changing them mid-session is destructive — you'd lose the
    /// ability to click "Apply" to revert.
    static let remappable: [PhysicalButton] = [
        .middle, .sideForward, .sideBack, .dpiToggle
    ]
}

enum ButtonAction: Codable, Equatable, Hashable {
    /// Legacy NGenuity2 codes. PF002 has its own Back/Forward order.
    case mouseButton(MouseFunctionCode)
    /// Hardware DPI cycling. `0x07` assignment type, code `0x08`.
    case dpiToggle
    /// Non-standard HyperX media function table (0x03 type byte).
    case media(MediaFunctionCode)
    /// Retained so profiles from 1.0.1 and 1.0.2 can display and replace an old assignment.
    case macNavigation(NavigationShortcut)

    enum NavigationShortcut: UInt8, Codable {
        // USB HID keyboard usages for the bracket keys.
        case back = 0x2F, forward = 0x30

        var title: String {
            switch self {
            case .back:    return String(localized: "Legacy shortcut (⌘[)")
            case .forward: return String(localized: "Legacy shortcut (⌘])")
            }
        }
    }

    enum MouseFunctionCode: Int, CaseIterable, Identifiable, Codable {
        case left = 0x01, right = 0x02, middle = 0x03, forward = 0x04, back = 0x05
        var id: Int { rawValue }
        var title: String {
            switch self {
            case .left:    return String(localized: "Left click")
            case .right:   return String(localized: "Right click")
            case .middle:  return String(localized: "Middle click")
            case .forward: return String(localized: "Forward")
            case .back:    return String(localized: "Back")
            }
        }
    }

    enum MediaFunctionCode: Int, CaseIterable, Identifiable, Codable {
        case playPause = 0x00, stop = 0x01, previous = 0x02, next = 0x03
        case mute = 0x04, volumeDown = 0x05, volumeUp = 0x06
        var id: Int { rawValue }
        var title: String {
            switch self {
            case .playPause:  return String(localized: "Play / pause")
            case .stop:       return String(localized: "Stop")
            case .previous:   return String(localized: "Previous track")
            case .next:       return String(localized: "Next track")
            case .mute:       return String(localized: "Mute")
            case .volumeDown: return String(localized: "Volume down")
            case .volumeUp:   return String(localized: "Volume up")
            }
        }
    }

    /// Type and code for actions that fit in a single D4 assignment.
    var simpleBinding: (type: UInt8, code: UInt8)? {
        switch self {
        case .mouseButton(let c): return (0x01, UInt8(c.rawValue))
        case .media(let c):       return (0x03, UInt8(c.rawValue))
        case .dpiToggle:          return (0x07, 0x08)
        case .macNavigation:      return nil
        }
    }

    var title: String {
        switch self {
        case .mouseButton(let c): return c.title
        case .media(let c):       return String(localized: "Media: \(c.title)")
        case .dpiToggle:          return String(localized: "DPI cycle")
        case .macNavigation(let shortcut): return shortcut.title
        }
    }

    /// What a freshly-flashed device reports for each physical button.
    /// We seed the editor with these so the user sees factory defaults
    /// before they change anything.
    static func factoryDefault(for button: PhysicalButton) -> ButtonAction {
        switch button {
        case .left:        return .mouseButton(.left)
        case .right:       return .mouseButton(.right)
        case .middle:      return .mouseButton(.middle)
        case .sideForward: return .mouseButton(.forward)
        case .sideBack:    return .mouseButton(.back)
        case .dpiToggle:   return .dpiToggle
        }
    }
}

struct ButtonAssignment: Codable, Equatable, Identifiable, Hashable {
    var id: Int { button.rawValue }
    let button: PhysicalButton
    var action: ButtonAction
}

/// Aggregated mouse-side state observed by the view model.
enum MouseStatus: Equatable {
    case unknown
    case connected
    case disconnected
    case permissionRequired
    case error(String)
}
