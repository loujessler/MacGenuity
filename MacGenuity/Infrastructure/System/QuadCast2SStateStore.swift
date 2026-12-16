//
//  QuadCast2SStateStore.swift
//  MacGenuity
//
//  Persists the full lighting editor state per CoreAudio device UID.
//  Report 6 is write-only on the tested firmware, so the store also remembers
//  the last lighting mode successfully selected by MacGenuity.
//

import Foundation

@MainActor
final class QuadCast2SStateStore {
    private var preferencesByKey: [String: QuadCast2SLightingPreference] = [:]
    private let storage: DefaultsCollection

    init(defaults: UserDefaults = .standard) {
        storage = DefaultsCollection(defaults, key: "quadCast2S.lighting.v1")
        preferencesByKey = storage.dictionary()
    }

    func preference(for microphone: MicrophoneInfo) -> QuadCast2SLightingPreference {
        preferencesByKey[key(for: microphone)] ?? .default
    }

    func record(
        _ preference: QuadCast2SLightingPreference,
        for microphone: MicrophoneInfo
    ) {
        preferencesByKey[key(for: microphone)] = QuadCast2SLightingPreference(
            mode: preference.mode,
            configuration: preference.configuration
        )
        storage.save(preferencesByKey)
    }

    private func key(for microphone: MicrophoneInfo) -> String {
        microphone.uid.isEmpty
            ? microphone.displayName.lowercased()
            : microphone.uid
    }
}
