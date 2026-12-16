import Combine
import Foundation

@MainActor
final class DeviceStateStore: ObservableObject {
    @Published private(set) var statesByKey: [String: DeviceState] = [:]

    private let defaults: UserDefaults
    private let storage: DefaultsCollection
    private let multipleReceiversKey = "deviceStates.multipleReceivers.v1"
    private var selectedIdentity: (attachment: String, key: String)?
    private var preview: (key: String, lighting: DeviceLightingState)?
    private var modelsWithMultipleReceivers: Set<String>

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        modelsWithMultipleReceivers = Set(defaults.stringArray(forKey: multipleReceiversKey) ?? [])
        storage = DefaultsCollection(defaults, key: "deviceStates.v1")
        statesByKey = storage.dictionary()
    }

    /// Claim legacy data only once per source key. Never overwrite a conflicting
    /// cable/receiver profile or delete data used by an earlier app version.
    func select(_ device: DeviceFingerprint?, hasteID: Data?) {
        preview = nil
        selectedIdentity = nil
        guard let device, let hasteID, device.isPulsefireHasteWireless else { return }
        let key = device.preferenceKey(hasteID: hasteID)
        selectedIdentity = (device.attachmentKey, key)
        guard statesByKey[key] == nil else { return }
        let model = device.modelInterfaceKey
        let port = device.stableKey
        let individual = statesByKey[port]
        let shared = statesByKey[model]
        // A serial-less receiver's port snapshot may just mirror the shared
        // model record. All such aliases must share one migration claim.
        let mirrorsModel = device.serialNumber == nil && shared != nil && individual == shared
        let source = mirrorsModel || individual == nil ? model : port
        if source == model && modelsWithMultipleReceivers.contains(model) { return }
        guard let state = statesByKey[source] else { return }
        let owner = "deviceStates.owner." + source
        guard defaults.string(forKey: owner) == nil || defaults.string(forKey: owner) == key else { return }
        defaults.set(key, forKey: owner)
        statesByKey[key] = state
        storage.save(statesByKey)
    }

    private func physicalKey(_ device: DeviceFingerprint) -> String? {
        selectedIdentity?.attachment == device.attachmentKey ? selectedIdentity?.key : nil
    }

    func previewLighting(_ lighting: DeviceLightingState?, for device: DeviceFingerprint) {
        preview = lighting.map { (physicalKey(device) ?? device.stableKey, $0) }
    }

    func state(for fingerprint: DeviceFingerprint) -> DeviceState {
        var state = confirmedState(for: fingerprint)
        if let preview, preview.key == (physicalKey(fingerprint) ?? fingerprint.stableKey) {
            state.lighting = preview.lighting
        }
        return state
    }

    private func confirmedState(for fingerprint: DeviceFingerprint) -> DeviceState {
        if let key = physicalKey(fingerprint) { return statesByKey[key] ?? .default }
        if fingerprint.serialNumber == nil, !modelsWithMultipleReceivers.contains(fingerprint.modelInterfaceKey),
           let state = statesByKey[fingerprint.modelInterfaceKey] { return state }
        if let state = statesByKey[fingerprint.stableKey] { return state }
        guard !modelsWithMultipleReceivers.contains(fingerprint.modelInterfaceKey) else { return .default }
        return statesByKey[fingerprint.modelInterfaceKey] ?? .default
    }

    func setConnectedDevices(_ devices: [DeviceFingerprint], identified: Set<String> = []) {
        let groups = Dictionary(grouping: devices, by: \.modelInterfaceKey)
        let shared = groups.compactMap { $0.value.count > 1 ? $0.key : nil }
        if !modelsWithMultipleReceivers.isSuperset(of: shared) {
            modelsWithMultipleReceivers.formUnion(shared)
            defaults.set(modelsWithMultipleReceivers.sorted(), forKey: multipleReceiversKey)
        }
        // Keep a port snapshot for the known receiver in case a second one is attached later.
        var changed = false
        for device in devices where !modelsWithMultipleReceivers.contains(device.modelInterfaceKey) {
            guard !identified.contains(device.attachmentKey),
                  defaults.string(forKey: "deviceStates.owner." + device.modelInterfaceKey) == nil else { continue }
            let hasIndividualState = device.serialNumber != nil && statesByKey[device.stableKey] != nil
            if !hasIndividualState, let state = statesByKey[device.modelInterfaceKey],
               state != statesByKey[device.stableKey] {
                statesByKey[device.stableKey] = state
                changed = true
            }
        }
        if changed { storage.save(statesByKey) }
    }

    func update(_ fingerprint: DeviceFingerprint,
                _ transform: (inout DeviceState) -> Void)
    {
        var state = confirmedState(for: fingerprint)
        transform(&state)
        if let key = physicalKey(fingerprint) {
            statesByKey[key] = state
            storage.save(statesByKey)
            return
        }
        statesByKey[fingerprint.stableKey] = state
        if fingerprint.serialNumber == nil, fingerprint.stableKey != fingerprint.modelInterfaceKey,
           !modelsWithMultipleReceivers.contains(fingerprint.modelInterfaceKey) {
            // A receiver without a serial number can be moved to another USB port.
            statesByKey[fingerprint.modelInterfaceKey] = state
        }
        storage.save(statesByKey)
    }

    func record(lighting: DeviceLightingState, for fingerprint: DeviceFingerprint) {
        preview = nil
        update(fingerprint) { $0.lighting = lighting }
    }

    func record(dpi: DeviceDPIState, for fingerprint: DeviceFingerprint) {
        update(fingerprint) { $0.dpi = dpi }
    }
}
