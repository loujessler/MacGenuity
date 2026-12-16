import Foundation

struct DeviceLightingState: Codable, Equatable {
    var target: LEDTarget
    var effect: LEDEffect
    var color: RGBColor
    /// User brightness (0–100). The selected profile encodes it for the device.
    var brightness: Int
    /// Software RGB attenuation (0–255). Multiplied into R/G/B before the
    /// packet is built — independent from `brightness` and applies to all
    /// effects. Intended to feel like NGENUITY's "Opacity" slider.
    var opacity: Int
    var speed: Int
    var includeHasteProbe: Bool

    static let `default` = DeviceLightingState(
        target: .logo,
        effect: .staticColor,
        color: PresetColor.red.rgb,
        brightness: 100,
        opacity: 255,
        speed: 0,
        includeHasteProbe: false
    )

    /// Pre-multiplies `color` by `opacity / 255`. Returned colour is what
    /// actually goes on the wire.
    var effectiveColor: RGBColor {
        let alpha = max(0, min(255, opacity))
        let scale = Double(alpha) / 255.0
        let safe = color.clamped()
        return RGBColor(
            red:   Int((Double(safe.red)   * scale).rounded()),
            green: Int((Double(safe.green) * scale).rounded()),
            blue:  Int((Double(safe.blue)  * scale).rounded())
        )
    }

    /// PF002 stores pre-scaled frames. Apply intensity to the entire effect, including the spectrum palette.
    var frameBrightness: Int {
        (min(100, max(0, brightness)) * min(255, max(0, opacity)) + 127) / 255
    }
}

extension DeviceLightingState {
    /// Presets written before software opacity was added share this flat schema.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        target = try c.decode(LEDTarget.self, forKey: .target)
        effect = try c.decode(LEDEffect.self, forKey: .effect)
        color = try c.decode(RGBColor.self, forKey: .color)
        brightness = try c.decode(Int.self, forKey: .brightness)
        opacity = try c.decodeIfPresent(Int.self, forKey: .opacity) ?? 255
        speed = try c.decode(Int.self, forKey: .speed)
        includeHasteProbe = try c.decode(Bool.self, forKey: .includeHasteProbe)
    }
}

/// One DPI level entry — matches NGENUITY's "DPI Settings" rows: a value,
/// an indicator colour, and an enabled flag (NGENUITY enables 5 by default
/// but lets the user disable individual levels via the radio bitmap).
struct DPILevel: Codable, Equatable, Identifiable {
    var id: Int { index }
    /// 1-based profile index (1…5), shown in the UI as "DPI 1", "DPI 2", …
    let index: Int
    var dpi: Int
    var color: RGBColor
    var enabled: Bool
}

struct DeviceDPIState: Codable, Equatable {
    /// Always 5 entries with `index` 1…5; profile slots a Pulsefire device
    /// supports. Disabled entries simply don't get cycled when the user
    /// presses the on-mouse DPI button.
    var levels: [DPILevel]
    /// 1-based active profile index.
    var activeProfile: Int

    func isEnabled(_ index: Int) -> Bool {
        levels.contains { $0.index == index && $0.enabled }
    }

    static func clampDPI(_ dpi: Int, forHasteWireless: Bool) -> Int {
        let step = forHasteWireless ? 100 : 50
        let minimum = forHasteWireless ? 200 : 50
        return max(minimum, min(16_000, dpi)) / step * step
    }

    func normalized(forHasteWireless: Bool = false) -> DeviceDPIState {
        var safeLevels = Self.default.levels.map { fallback -> DPILevel in
            guard var level = levels.first(where: { $0.index == fallback.index }) else {
                return fallback
            }
            level.dpi = Self.clampDPI(level.dpi, forHasteWireless: forHasteWireless)
            level.color = level.color.clamped()
            return level
        }
        var selected = max(1, min(5, activeProfile))
        if !safeLevels.contains(where: { $0.enabled }) {
            safeLevels[selected - 1].enabled = true
        }
        if !safeLevels[selected - 1].enabled {
            selected = safeLevels.first(where: { $0.enabled })?.index ?? selected
        }
        return DeviceDPIState(levels: safeLevels, activeProfile: selected)
    }

    static let `default` = DeviceDPIState(
        levels: [
            DPILevel(index: 1, dpi: 400,  color: PresetColor.red.rgb,    enabled: true),
            DPILevel(index: 2, dpi: 800,  color: PresetColor.yellow.rgb, enabled: true),
            DPILevel(index: 3, dpi: 1600, color: PresetColor.green.rgb,  enabled: true),
            DPILevel(index: 4, dpi: 3200, color: PresetColor.blue.rgb,   enabled: true),
            DPILevel(index: 5, dpi: 6400, color: PresetColor.white.rgb,  enabled: false)
        ],
        activeProfile: 2
    )
}

/// Per-device button-remap state. Keyed by physical button so missing
/// entries fall back to the factory default in `ButtonAction.factoryDefault`.
struct DeviceButtonState: Codable, Equatable {
    var assignments: [ButtonAssignment]

    static let `default` = DeviceButtonState(
        assignments: PhysicalButton.allCases.map { btn in
            ButtonAssignment(button: btn, action: ButtonAction.factoryDefault(for: btn))
        }
    )

    /// Returns the assignment for `button`, falling back to factory default
    /// if the device hasn't been customised yet.
    func action(for button: PhysicalButton) -> ButtonAction {
        assignments.first(where: { $0.button == button })?.action
            ?? ButtonAction.factoryDefault(for: button)
    }
}

struct DeviceState: Codable, Equatable {
    var lighting: DeviceLightingState
    var dpi: DeviceDPIState
    var buttons: DeviceButtonState

    static let `default` = DeviceState(
        lighting: .default,
        dpi: .default,
        buttons: .default
    )

    // Custom decoder: legacy stores written before `buttons` was added
    // would otherwise fail to decode, dropping all per-device state.
    enum CodingKeys: String, CodingKey { case lighting, dpi, buttons }

    init(lighting: DeviceLightingState, dpi: DeviceDPIState, buttons: DeviceButtonState) {
        self.lighting = lighting
        self.dpi = dpi
        self.buttons = buttons
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.lighting = try container.decode(DeviceLightingState.self, forKey: .lighting)
        self.dpi = try container.decode(DeviceDPIState.self, forKey: .dpi).normalized()
        self.buttons = try container.decodeIfPresent(DeviceButtonState.self, forKey: .buttons)
            ?? .default
    }
}
