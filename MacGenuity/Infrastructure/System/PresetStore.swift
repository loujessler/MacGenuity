//
//  PresetStore.swift
//  MacGenuity
//
//  Persists user-created lighting presets and a recent-colors strip.
//

import Foundation
import Combine

struct LightingPreset: Codable, Identifiable, Equatable {
    let id: UUID
    let name: String
    let lightingState: DeviceLightingState

    init(id: UUID = UUID(), name: String, state: DeviceLightingState) {
        self.id = id
        self.name = name
        lightingState = state
    }

    // Keep the v1 fields flat for old installations.
    private enum CodingKeys: String, CodingKey { case id, name }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        lightingState = try DeviceLightingState(from: decoder)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try lightingState.encode(to: encoder)
    }
}

@MainActor
final class PresetStore: ObservableObject {
    @Published private(set) var presets: [LightingPreset] {
        didSet { presetStorage.save(presets) }
    }
    @Published private(set) var recentColors: [RGBColor] {
        didSet { colorStorage.save(recentColors) }
    }

    private let presetStorage: DefaultsCollection
    private let colorStorage: DefaultsCollection
    private let recentColorLimit = 12

    init(defaults: UserDefaults = .standard) {
        presetStorage = DefaultsCollection(defaults, key: "lightingPresets.v1")
        colorStorage = DefaultsCollection(defaults, key: "recentColors.v1")
        _presets = Published(initialValue: presetStorage.array())
        _recentColors = Published(initialValue: colorStorage.array())
    }

    // MARK: - Presets

    func add(_ preset: LightingPreset) {
        if let idx = presets.firstIndex(where: { $0.id == preset.id }) {
            presets[idx] = preset
        } else {
            presets.append(preset)
        }
    }

    func remove(_ preset: LightingPreset) {
        presets.removeAll { $0.id == preset.id }
    }

    // MARK: - Recent colors

    func recordColor(_ color: RGBColor) {
        let clamped = color.clamped()
        var list = recentColors.filter { $0 != clamped }
        list.insert(clamped, at: 0)
        if list.count > recentColorLimit {
            list = Array(list.prefix(recentColorLimit))
        }
        recentColors = list
    }
}
