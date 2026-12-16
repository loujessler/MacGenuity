import Foundation

extension RegressionTests {
    @MainActor
    static func testRecovery(_ mouse: DeviceFingerprint) throws {
        let suite = "Recovery.\(UUID())"
        let db = UserDefaults(suiteName: suite)!
        defer { db.removePersistentDomain(forName: suite) }
        func mixed<T: Encodable>(_ key: String, _ item: T, named name: String? = nil) throws -> Data {
            let value = try JSONSerialization.jsonObject(with: JSONEncoder().encode(item))
            let broken: [String: Any] = ["mode": "unknown"]
            let json: Any
            if let name { json = [name: value, "invalid": broken] }
            else { json = [value, broken] }
            let bytes = try JSONSerialization.data(withJSONObject: json)
            db.set(bytes, forKey: key)
            return bytes
        }

        var state = DeviceLightingState.default
        state.brightness = 72
        state.speed = 42
        let a = LightingPreset(name: "A", state: state)
        var flat = try JSONSerialization.jsonObject(with: JSONEncoder().encode(a)) as! [String: Any]
        precondition(Set(flat.keys) == ["id", "name", "target", "effect", "color", "brightness", "opacity", "speed", "includeHasteProbe"])
        flat.removeValue(forKey: "opacity")
        let legacy = try JSONDecoder().decode(LightingPreset.self, from: JSONSerialization.data(withJSONObject: flat))
        precondition(legacy == a)
        let presets = try mixed("lightingPresets.v1", a)
        let colors = try mixed("recentColors.v1", a.lightingState.color)
        let store = PresetStore(defaults: db)
        precondition(db.data(forKey: "lightingPresets.v1") == presets, "Loading overwrote the original presets")
        precondition(db.data(forKey: "recentColors.v1") == colors)
        precondition(store.presets == [a] && store.recentColors == [a.lightingState.color])
        store.add(a)
        store.recordColor(.init(red: 5, green: 6, blue: 7))
        precondition(db.data(forKey: "lightingPresets.v1.recovery") == presets)
        precondition(db.data(forKey: "recentColors.v1.recovery") == colors)
        let unreadable = Data("truncated".utf8)
        db.set(unreadable, forKey: "recentColors.v1")
        let empty = PresetStore(defaults: db)
        precondition(empty.recentColors.isEmpty && db.data(forKey: "recentColors.v1") == unreadable)
        empty.recordColor(a.lightingState.color)
        precondition(db.dictionaryRepresentation().values.contains { ($0 as? Data) == unreadable })
        precondition(db.data(forKey: "recentColors.v1.recovery") == colors)

        var profile = DeviceState.default
        profile.lighting.brightness = 32
        let original = try mixed("deviceStates.v1", profile, named: mouse.stableKey)
        let devices = DeviceStateStore(defaults: db)
        precondition(devices.state(for: mouse) == profile)
        devices.record(dpi: .default, for: mouse)
        precondition(db.data(forKey: "deviceStates.v1.recovery") == original)
        var receiver = mouse
        receiver.locationID = 123
        let identityA = Data([1, 2, 3, 4, 5, 6, 7, 8])
        let identityB = Data([2, 2, 3, 4, 5, 6, 7, 8])
        devices.setConnectedDevices([receiver])
        devices.select(receiver, hasteID: identityA)
        precondition(devices.state(for: receiver) == profile)
        var moved = receiver
        moved.locationID = 456
        moved.registryEntryID = 9
        let reopened = DeviceStateStore(defaults: db)
        reopened.setConnectedDevices([moved])
        reopened.select(moved, hasteID: identityB)
        precondition(reopened.state(for: moved) == .default, "Legacy port aliases must not migrate to a second physical ID")
        reopened.select(moved, hasteID: identityA)
        precondition(reopened.state(for: moved) == profile)

        var distinct = profile
        distinct.lighting.brightness = 80
        let records = [mouse.modelInterfaceKey: profile, moved.stableKey: distinct]
        db.set(try JSONEncoder().encode(records), forKey: "deviceStates.v1")
        let conflict = DeviceStateStore(defaults: db)
        conflict.setConnectedDevices([moved], identified: [moved.attachmentKey])
        conflict.select(moved, hasteID: identityB)
        precondition(conflict.state(for: moved) == distinct && conflict.statesByKey[mouse.modelInterfaceKey] == profile)
        let mic = MicrophoneInfo(id: 4, name: "QuadCast", manufacturer: "HyperX", uid: "uid", sampleRate: nil,
                                 inputStreamCount: 1, volumePercent: nil, isMuted: nil, isDefaultInput: false)
        var pref = QuadCast2SLightingPreference.default
        pref.mode = .hostEffect
        let cast = try mixed("quadCast2S.lighting.v1", pref, named: mic.uid)
        let casts = QuadCast2SStateStore(defaults: db)
        precondition(casts.preference(for: mic).mode == .hostEffect)
        casts.record(.default, for: mic)
        precondition(db.data(forKey: "quadCast2S.lighting.v1.recovery") == cast)
        let key = "batteryHistory.v2." + mouse.stableKey
        let now = Date()
        let sample = BatterySample(date: now, percent: 60, isCharging: false)
        let battery = try mixed(key, sample)
        let history = BatteryHistory(defaults: db)
        history.selectDevice(mouse)
        precondition(history.samples == [sample])
        history.record(percent: 55, isCharging: false)
        precondition(db.data(forKey: key + ".recovery") == battery)
        let expired = BatterySample(date: now.addingTimeInterval(-86400), percent: 70, isCharging: false)
        db.set(try JSONEncoder().encode([expired, sample]), forKey: key)
        let fresh = BatteryHistory(defaults: db)
        fresh.selectDevice(mouse)
        precondition(fresh.samples == [sample])
        fresh.refreshWindow(at: now.addingTimeInterval(BatteryHistory.timeWindow))
        precondition(fresh.samples == [sample])
        fresh.refreshWindow(at: now.addingTimeInterval(BatteryHistory.timeWindow + 1))
        precondition(fresh.samples.isEmpty)
        let future = BatterySample(date: now.addingTimeInterval(3600), percent: 66, isCharging: false)
        db.set(try JSONEncoder().encode([future] + Array(repeating: sample, count: 1201)), forKey: key)
        let bounded = BatteryHistory(defaults: db)
        bounded.selectDevice(mouse)
        precondition(bounded.samples.count == 1200 && !bounded.samples.contains(future))
        print("Recovery and battery retention tests passed")
    }
}
