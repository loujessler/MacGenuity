import AppKit
import Combine
import Foundation

private final class SilentLogger: LoggerType {
    func log(_ level: LogLevel, _ channel: LogChannel, _ message: @autoclosure () -> String) {}
}

private final class FakeDeviceService: DeviceService {
    var fingerprint: DeviceFingerprint
    var devices: [DeviceFingerprint]
    var selections: [String?] = []
    var access: HIDAccessState = .granted
    var battery: BatteryState? = BatteryState(percent: 60, isCharging: false)
    var dpi: DeviceDPIState?
    var wheelColour: WheelColour?
    var snapshotError: HIDError?
    var disconnectCount = 0
    var probeError: HIDError?
    var hasteConnections: [String: HasteConnection] = [:]
    var probeCount = 0
    var permissionRequests = 0
    var lightingColors: [RGBColor] = []
    var brightnessValues: [Int] = []
    var keepaliveCount = 0
    var lightingCommits: [Bool] = []
    var directModes: [Bool] = []
    var lightingError: HIDError?
    var dpiError: HIDError?
    var sentButtons: [ButtonAssignment] = []
    var selectionGate: CheckedContinuation<Void, Never>?
    var delaySelection = false

    init(fingerprint: DeviceFingerprint) {
        self.fingerprint = fingerprint
        self.devices = [fingerprint]
    }
    func currentAccessState() -> HIDAccessState { access }
    func requestAccess() async -> HIDAccessState {
        permissionRequests += 1
        return access
    }
    func probe() async throws -> DeviceSnapshot {
        probeCount += 1
        if let probeError { throw probeError }
        return DeviceSnapshot(info: nil, battery: battery, error: snapshotError, dpi: dpi, wheelColour: wheelColour)
    }
    func availableDevices() -> [DeviceFingerprint] { devices }
    func hasteConnection(for fingerprint: DeviceFingerprint) async -> HasteConnection? {
        hasteConnections[fingerprint.attachmentKey]
    }
    func setActiveDevice(_ fingerprint: DeviceFingerprint?) async {
        selections.append(fingerprint?.stableKey)
        if let fingerprint { self.fingerprint = fingerprint }
    }
    func snapshotProfile() async -> ActiveProfileSnapshot? {
        ActiveProfileSnapshot(identifier: "test", displayName: "Test mouse", author: "Tests",
            capabilities: [.info, .battery, .lighting, .dpiProfiles, .hasteDirect, .buttons],
            fingerprint: fingerprint)
    }
    func applyLighting(target: LEDTarget, effect: LEDEffect, color: RGBColor,
                       brightness: Int, speed: Int, includeHasteProbe: Bool, persist: Bool) async throws {
        if let lightingError { throw lightingError }
        lightingColors.append(color)
        brightnessValues.append(brightness)
        lightingCommits.append(persist)
        directModes.append(includeHasteProbe)
    }
    func applyDPI(profile: Int, dpi: Int) async throws {}
    func applyDPIBatch(levels: [DPILevel], activeProfile: Int) async throws {}
    func selectDPIProfile(_ profile: Int) async throws {
        if let dpiError { throw dpiError }
        if delaySelection {
            await withCheckedContinuation { selectionGate = $0 }
        }
    }
    func sendHasteDirectFrame(_ color: RGBColor) async throws { keepaliveCount += 1 }
    func applyButtonAssignment(_ assignment: ButtonAssignment) async throws {}
    func applyButtonAssignments(_ assignments: [ButtonAssignment]) async throws { sentButtons = assignments }
    func diagnosticsCandidates() -> [DiagnosticsCandidate] { [] }
    func sendRawPacket(_ bytes: Data, to fingerprint: DeviceFingerprint, sendKind: ProfilePacket.SendKind,
                       receiveKind: ProfilePacket.ReceiveKind) async throws -> Data? { nil }
    func disconnect() async { disconnectCount += 1 }
}

private final class FakeAudioService: AudioService {
    var muteWrites: [(id: UInt32, action: MicrophoneMuteAction)] = []
    var acceptsMute = true
    var appliesMute = true
    var reportsSystemMute = true
    var microphones = [MicrophoneInfo(id: 7, name: "HyperX SoloCast", manufacturer: "HyperX",
        uid: "test-solocast", sampleRate: 96_000, inputStreamCount: 1,
        volumePercent: 75, isMuted: false, isDefaultInput: true,
        canSetMute: true, canSetVolume: true)]
    func connectedMicrophones() -> [MicrophoneInfo] {
        precondition(!Thread.isMainThread, "Device discovery must not stall the settings window")
        return microphones
    }
    func soloCastHardwareMute(for uid: String) -> Bool? {
        precondition(!Thread.isMainThread, "Polling USB mute must leave the main thread available for input")
        return microphones.first { $0.uid == uid }?.hardwareMuted
    }
    func applyMicrophoneMute(_ action: MicrophoneMuteAction, for mic: MicrophoneInfo) -> Bool {
        muteWrites.append((mic.id, action))
        guard acceptsMute, let i = microphones.firstIndex(where: { $0.uid == mic.uid }) else { return false }
        if appliesMute {
            switch action {
            case .system(let muted): microphones[i].isMuted = reportsSystemMute ? muted : nil
            case .soloCastHardware(let muted): microphones[i].hardwareMuted = muted
            }
        }
        return true
    }
    func setMicrophoneVolume(_ scalar: Float, for mic: MicrophoneInfo) -> Bool { true }
}

private final class FakeQuadCastService: QuadCast2SService {
    var effectWrites = 0
    func snapshot() async -> QuadCast2SHardwareState { .disconnected }
    func applyStaticLighting(color: RGBColor, brightness: Int) async throws {}
    func applyLightingEffect(_ configuration: QuadCast2SEffectConfiguration) async throws { effectWrites += 1 }
    func stopLightingEffect() async {}
    func restoreAutonomousLighting() async throws {}
}

@MainActor
enum ViewModelTests {
    private static func testMicrophoneMute(_ model: DeviceViewModel, audio: FakeAudioService) async throws {
        let original = audio.microphones
        defer { audio.microphones = original }
        let solo = original[0]
        let other = MicrophoneInfo(id: 8, name: "HyperX QuadCast", manufacturer: "HyperX", uid: "other",
            sampleRate: nil, inputStreamCount: 1, volumePercent: 50, isMuted: false, isDefaultInput: false,
            canSetMute: true)
        audio.microphones.append(other)
        precondition(audio.muteWrites.isEmpty, "Discovery, startup and refresh must only read mute")
        for systemMute in [false, nil] as [Bool?] {
            audio.microphones[0].isMuted = systemMute
            await model.applyMicrophoneMute(.system(true), for: solo)
            await model.applyMicrophoneMute(.system(false), for: solo)
            await model.applyMicrophoneMute(.soloCastHardware(true), for: solo)
            precondition(model.microphones[0].muteStatus == "Touch sensor" && audio.muteWrites.isEmpty)
        }

        audio.microphones[0].hardwareMuted = false
        audio.microphones[0].isMuted = true
        NotificationCenter.default.post(name: .microphoneStateChanged, object: nil)
        try await waitUntil { model.microphones[0].needsSystemUnmute }
        precondition(model.microphones[0].muteStatus == "macOS muted")
        await model.applyMicrophoneMute(.system(true), for: solo)
        await model.applyMicrophoneMute(.soloCastHardware(false), for: solo)
        audio.microphones[0].canSetMute = false
        await model.applyMicrophoneMute(.system(false), for: solo)
        precondition(audio.muteWrites.isEmpty, "A stale or read-only system mute must never be cleared implicitly")

        audio.microphones[0].canSetMute = true
        audio.acceptsMute = false
        await model.applyMicrophoneMute(.system(false), for: solo)
        precondition(model.microphoneMessages[solo.id] != nil && model.microphones[0].isMuted == true)
        audio.acceptsMute = true
        audio.appliesMute = false
        await model.applyMicrophoneMute(.system(false), for: solo)
        precondition(model.microphoneMessages[solo.id] != nil, "An accepted write alone cannot confirm an unmute")
        audio.appliesMute = true
        audio.reportsSystemMute = false
        await model.applyMicrophoneMute(.system(false), for: solo)
        precondition(model.microphones[0].isMuted == nil && model.microphoneMessages[solo.id] != nil)
        audio.microphones[0].isMuted = true
        audio.reportsSystemMute = true
        await model.applyMicrophoneMute(.system(false), for: solo)
        precondition(model.microphones[0].isMuted == false && model.microphones[0].muteStatus == "Mic on")
        precondition(model.microphoneMessages[solo.id] == nil && audio.microphones[1] == other)
        precondition(audio.muteWrites.allSatisfy { $0.id == solo.id && $0.action == .system(false) })

        await model.applyMicrophoneMute(.soloCastHardware(true), for: solo)
        precondition(model.microphones[0].muteStatus == "Muted" && model.microphones[0].isMuted == false)
        await model.applyMicrophoneMute(.soloCastHardware(false), for: solo)
        precondition(model.microphones[0].hardwareMuted == false && model.microphoneMessages[solo.id] == nil)
        audio.appliesMute = false
        await model.applyMicrophoneMute(.soloCastHardware(true), for: solo)
        precondition(model.microphoneMessages[solo.id] != nil)
        audio.appliesMute = true
        let visible = model.microphones[0]
        let writesBeforeTap = audio.muteWrites.count
        audio.microphones[0].hardwareMuted = true
        let watcher = Task { await model.observeSoloCastMute(for: visible) }
        try await waitUntil { model.microphones[0].hardwareMuted == true && model.microphoneMessages[solo.id] == nil }
        watcher.cancel()
        await watcher.value
        precondition(model.microphones[0].isMuted == false && audio.muteWrites.count == writesBeforeTap)

        await model.applyMicrophoneMute(.system(true), for: other)
        precondition(audio.muteWrites.last?.id == other.id && audio.microphones[1].isMuted == true)
        let count = audio.muteWrites.count
        audio.microphones.removeFirst()
        await model.applyMicrophoneMute(.system(false), for: solo)
        precondition(audio.muteWrites.count == count, "A disconnected microphone cannot change another input")
        precondition(SoloCastMute.locationID(for: "AppleUSBAudioEngine:HP, Inc:HyperX SoloCast:111000:1") == 0x111000)
        for uid in ["test-solocast", "AppleUSBAudioEngine:HP, Inc:HyperX SoloCast:serial:1",
                    "AppleUSBAudioEngine:HP, Inc:HyperX QuadCast:111000:1"] {
            precondition(SoloCastMute.locationID(for: uid) == nil)
        }
    }

    private static func waitUntil(_ condition: () -> Bool) async throws {
        for _ in 0..<150 {
            if condition() { return }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        preconditionFailure("Timed out waiting for an automatic device refresh")
    }

    static func run(fingerprint: DeviceFingerprint, soloCast: DeviceFingerprint,
                    unrelated: DeviceFingerprint) async throws {
        let suite = "MacGenuity.Tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let service = FakeDeviceService(fingerprint: fingerprint)
        let audio = FakeAudioService()
        let store = DeviceStateStore(defaults: defaults)
        let logger = SilentLogger()
        let castService = FakeQuadCastService()
        let viewModel = DeviceViewModel(deviceService: service, audioService: audio,
            quadCast2SService: castService,
            history: BatteryHistory(defaults: defaults, logger: logger),
            presetStore: PresetStore(defaults: defaults), deviceStates: store,
            quadCast2SStates: QuadCast2SStateStore(defaults: defaults), logger: logger)
        var permissionWindows = 0
        viewModel.showInputMonitoringHelp = { permissionWindows += 1 }
        let input = DeviceFingerprint(vendorID: fingerprint.vendorID, productID: 0x16E1,
            product: "HyperX Pulsefire Dart", usagePage: 1, usage: 2, maxInput: 8, maxOutput: 0, maxFeature: 0)
        service.devices = [input]
        service.access = .unknown
        await viewModel.refresh()
        await viewModel.refresh()
        precondition(service.permissionRequests == 1, "Request undecided access once")
        precondition(permissionWindows == 1 && viewModel.status == .permissionRequired)
        service.access = .denied
        await viewModel.refresh()
        precondition(service.probeCount == 0 && service.permissionRequests == 1 && permissionWindows == 1,
                     "Protected interfaces must wait for a grant without repeating prompts")
        service.devices = [unrelated, soloCast]
        await viewModel.refresh()
        precondition(viewModel.status == .disconnected && !viewModel.microphones.isEmpty)
        precondition(service.probeCount == 0, "Microphones and unrelated HID devices must not receive mouse probes")
        service.devices.append(fingerprint)
        service.dpi = DeviceDPIState(levels: DeviceDPIState.default.levels, activeProfile: 3)
        service.wheelColour = .multicolour
        await viewModel.refresh()
        precondition(viewModel.battery?.percent == 60)
        precondition(viewModel.reportedDPI?.activeProfile == 3 && viewModel.wheelColour == .multicolour)
        precondition(viewModel.selectedDeviceKey == fingerprint.stableKey)
        precondition(service.permissionRequests == 1 && permissionWindows == 1)
        precondition(viewModel.status == .connected, "Vendor control must work if its own open succeeds")
        let primary = ButtonAssignment(button: .left, action: .mouseButton(.right))
        let side = ButtonAssignment(button: .sideBack, action: .media(.mute))
        store.record(buttons: DeviceButtonState(assignments: [primary]), for: fingerprint)
        await viewModel.applyButtonAssignments([ButtonAssignment(button: .left, action: .mouseButton(.left)), side])
        precondition(service.sentButtons == [side], "Applying a remap must leave primary clicks alone")
        precondition(store.state(for: fingerprint).buttons.action(for: .left) == primary.action)
        precondition(store.state(for: fingerprint).buttons.action(for: .sideBack) == side.action)
        var onPort = fingerprint
        onPort.locationID = 123
        precondition(store.state(for: onPort).buttons.action(for: .sideBack) == side.action,
                     "Existing model-keyed settings must survive the receiver key migration")
        var moved = onPort
        moved.locationID = 456
        store.setConnectedDevices([onPort])
        var portLighting = DeviceLightingState.default
        portLighting.color = PresetColor.yellow.rgb
        store.record(lighting: portLighting, for: onPort)
        store.setConnectedDevices([moved])
        precondition(store.state(for: moved).lighting == portLighting,
                     "A single receiver without a serial must retain edits when moved to a new port")
        portLighting.color = PresetColor.purple.rgb
        store.record(lighting: portLighting, for: moved)
        store.setConnectedDevices([onPort])
        precondition(store.state(for: onPort).lighting == portLighting,
                     "Moving back to a known port must not restore an obsolete configuration")
        var additional = onPort
        additional.locationID = 789
        store.setConnectedDevices([onPort, additional])
        precondition(store.state(for: additional).lighting == .default,
                     "An additional receiver must not inherit the first receiver's configuration")
        store.record(lighting: .default, for: additional)
        let reloaded = DeviceStateStore(defaults: defaults)
        reloaded.setConnectedDevices([additional])
        precondition(reloaded.state(for: onPort).lighting == portLighting && reloaded.state(for: additional).lighting == .default)
        store.setConnectedDevices(service.devices)
        let olderHistory = try JSONEncoder().encode([BatterySample(date: Date(), percent: 5, isCharging: false)])
        defaults.set(olderHistory, forKey: "batteryHistory.v1")
        let history = BatteryHistory(defaults: defaults, logger: logger)
        history.selectDevice(onPort)
        precondition(history.samples.isEmpty && defaults.data(forKey: "batteryHistory.v1") == olderHistory)
        let now = Date()
        history.record(percent: 80, isCharging: false, at: now.addingTimeInterval(-40_000))
        history.record(percent: 70, isCharging: false, at: now)
        history.selectDevice(fingerprint)
        precondition(!history.samples.contains { $0.percent == 70 })
        history.selectDevice(onPort)
        precondition(history.samples.map(\.percent) == [70])
        service.dpiError = .readTimeout
        let selected = await viewModel.selectDPIProfile(4, previewColor: PresetColor.red.rgb)
        precondition(!selected && store.state(for: fingerprint).dpi.activeProfile != 4)
        precondition(viewModel.dpiMessage != nil && viewModel.buttonsMessage == "Button assignments applied")
        service.dpiError = nil
        let startupSelections = service.selections
        let otherMouse = DeviceFingerprint(vendorID: fingerprint.vendorID, productID: 0x1234,
            product: "HyperX Pulsefire Dart", usagePage: 0xFF00, usage: 1,
            maxInput: 64, maxOutput: 64, maxFeature: 64)
        service.devices.insert(otherMouse, at: 0)
        await viewModel.refresh()
        precondition(service.selections == startupSelections, "A second mouse must not steal the active connection")

        let cable = DeviceFingerprint(vendorID: fingerprint.vendorID, productID: 0x048E,
            product: fingerprint.product, usagePage: fingerprint.usagePage, usage: fingerprint.usage,
            maxInput: 64, maxOutput: 64, maxFeature: 0, registryEntryID: 10, locationID: 456)
        let sameMouseID = Data([2, 2, 1, 2, 3, 4, 1, 0])
        let otherMouseID = Data([2, 2, 4, 3, 2, 1, 1, 0])
        service.hasteConnections[fingerprint.attachmentKey] = HasteConnection(identifier: sameMouseID, isLinked: true)
        await viewModel.refresh()
        let wirelessRowID = ConfigurableDevice.hid(fingerprint, hasteID: viewModel.hasteDeviceIDs[fingerprint.attachmentKey]).id
        let devicesBeforeCable = service.devices
        service.hasteConnections[cable.attachmentKey] = HasteConnection(identifier: sameMouseID, isLinked: nil)
        service.hasteConnections[fingerprint.attachmentKey] = HasteConnection(identifier: nil, isLinked: false)
        service.devices.append(cable)
        await viewModel.refresh()
        precondition(viewModel.activeProfile?.fingerprint == cable,
                     "Plugging in the same mouse must switch from the still-attached receiver")
        precondition(viewModel.availableDevices.contains(fingerprint) && !viewModel.configurableDevices.contains(fingerprint))
        precondition(ConfigurableDevice.hid(cable, hasteID: viewModel.hasteDeviceIDs[cable.attachmentKey]).id == wirelessRowID,
                     "A mouse must retain its settings row identity across transports")

        service.hasteConnections[fingerprint.attachmentKey] = HasteConnection(identifier: otherMouseID, isLinked: true)
        await viewModel.refresh()
        precondition(viewModel.configurableDevices.contains(fingerprint) && viewModel.configurableDevices.contains(cable),
                     "A second connected mouse of the same model must be listed separately")
        await viewModel.setActiveDevice(fingerprint)
        precondition(viewModel.activeProfile?.fingerprint == fingerprint,
                     "An explicit selection of the other mouse must work while the cable is present")
        service.hasteConnections[fingerprint.attachmentKey] = HasteConnection(identifier: nil, isLinked: false)
        await viewModel.refresh()
        precondition(viewModel.configurableDevices.contains(fingerprint), "Keep a known different receiver while its mouse sleeps")
        service.devices = [cable]
        await viewModel.refresh()
        service.hasteConnections[fingerprint.attachmentKey] = nil
        service.devices = [fingerprint, cable]
        await viewModel.refresh()
        precondition(viewModel.configurableDevices.count == 2, "Keep both attachments when link status is unavailable")
        service.hasteConnections[fingerprint.attachmentKey] = HasteConnection(identifier: nil, isLinked: false)
        await viewModel.refresh()
        precondition(viewModel.configurableDevices == [cable], "An idle receiver with no identified mouse is not a second mouse")

        service.devices = devicesBeforeCable
        await viewModel.setActiveDevice(otherMouse)
        service.devices.append(cable)
        await viewModel.refresh()
        precondition(viewModel.activeProfile?.fingerprint == otherMouse,
                     "A Haste cable must not take over an unrelated mouse selection")
        service.devices = [fingerprint, cable]
        await viewModel.setActiveDevice(nil)
        precondition(viewModel.activeProfile?.fingerprint == cable)
        service.hasteConnections[fingerprint.attachmentKey] = HasteConnection(identifier: sameMouseID, isLinked: true)
        service.devices = [otherMouse, fingerprint]
        await viewModel.refresh()
        precondition(viewModel.activeProfile?.fingerprint == fingerprint,
                     "Unplugging the cable must return to the receiver of the same mouse")

        service.devices = devicesBeforeCable
        service.devices.removeAll { $0 == fingerprint }
        await viewModel.refresh()
        precondition(viewModel.activeProfile?.fingerprint == otherMouse, "Unplugging the active mouse must select the remaining mouse")
        service.devices = [soloCast, unrelated]
        await viewModel.refresh()
        precondition(viewModel.activeProfile == nil && viewModel.battery == nil && viewModel.selectedDeviceKey == nil)
        precondition(viewModel.reportedDPI == nil && viewModel.wheelColour == nil)
        viewModel.start()
        service.devices.append(fingerprint)
        NotificationCenter.default.post(name: .hidDevicesChanged, object: nil)
        try await waitUntil { viewModel.activeProfile != nil }
        precondition(viewModel.activeProfile?.fingerprint == fingerprint, "Reconnecting a mouse must not require a UI selection")
        service.devices = [soloCast]
        NotificationCenter.default.post(name: .hidDevicesChanged, object: nil)
        try await waitUntil { viewModel.activeProfile == nil }
        precondition(viewModel.activeProfile == nil && viewModel.microphones.count == 1,
                     "A receiver removal must refresh before the next polling interval")
        service.devices.append(fingerprint)
        NotificationCenter.default.post(name: .hidDevicesChanged, object: nil)
        try await waitUntil { viewModel.activeProfile != nil }
        precondition(viewModel.activeProfile?.fingerprint == fingerprint)
        // USB may resume after the wake notification without another matching callback.
        service.devices = [soloCast, otherMouse]
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.didWakeNotification, object: nil)
        try await waitUntil { service.disconnectCount == 1 && viewModel.status == .disconnected }
        service.devices.append(fingerprint)
        service.battery = nil
        service.snapshotError = .mouseAsleep
        try await waitUntil { viewModel.mouseAsleep && viewModel.activeProfile?.fingerprint == fingerprint }
        precondition(viewModel.status == .connected && viewModel.battery == nil && !viewModel.microphones.isEmpty,
                     "A sleeping mouse must keep its own tray panel alongside the microphone")
        service.snapshotError = nil
        service.battery = BatteryState(percent: 72, isCharging: false)
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.didWakeNotification, object: nil)
        try await waitUntil { service.disconnectCount == 2 && viewModel.battery?.percent == 72 }
        precondition(!viewModel.mouseAsleep && service.permissionRequests == 1 && service.lightingCommits.isEmpty)
        let probes = service.probeCount
        try await testMicrophoneMute(viewModel, audio: audio)
        await viewModel.setMicrophoneVolume(50, for: audio.microphones[0])
        precondition(service.probeCount == probes, "Audio changes must not poll HID")
        service.battery = nil
        await viewModel.refresh()
        precondition(viewModel.battery == nil && viewModel.lastUpdate == nil)
        service.battery = BatteryState(percent: 60, isCharging: false)
        await viewModel.refresh()
        service.access = .denied
        let windowsBeforeDenial = permissionWindows
        service.probeError = .notPermitted
        await viewModel.refresh()
        let deniedProbes = service.probeCount
        await viewModel.refresh()
        precondition(service.probeCount == deniedProbes, "Do not repeatedly open a denied vendor interface")
        precondition(viewModel.status == .permissionRequired && viewModel.activeProfile == nil && viewModel.battery == nil)
        var deniedAfterWake = false
        let statusObserver = viewModel.$status.dropFirst().sink { deniedAfterWake = $0 == .permissionRequired }
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.didWakeNotification, object: nil)
        try await waitUntil { deniedAfterWake }
        statusObserver.cancel()
        precondition(permissionWindows == windowsBeforeDenial + 1 && service.permissionRequests == 1)
        service.probeError = nil
        precondition(viewModel.microphones.count == 1, "HID permission must not hide SoloCast")
        var reattached = fingerprint
        reattached.registryEntryID = 2
        service.devices = [soloCast, reattached]
        await viewModel.refresh()
        precondition(service.probeCount == deniedProbes + 2 && viewModel.status == .connected,
                     "Retry the reattached receiver even if discovery never saw the gap")
        service.probeError = .notPermitted
        await viewModel.refresh()
        precondition(permissionWindows == windowsBeforeDenial + 2, "Offer recovery once for each new denial")
        service.probeError = nil
        service.access = .granted
        await viewModel.refresh()
        precondition(viewModel.status == .connected, "A new grant must retry the selected receiver")

        await viewModel.selectDPIProfile(3, previewColor: PresetColor.green.rgb)
        let writesBeforeSwitch = service.lightingColors.count
        await viewModel.setActiveDevice(fingerprint)
        try await Task.sleep(nanoseconds: 1_650_000_000)
        precondition(service.lightingColors.count == writesBeforeSwitch,
                     "Switching devices must cancel delayed lighting restoration")

        service.delaySelection = true
        let selection = Task { await viewModel.selectDPIProfile(2, previewColor: PresetColor.red.rgb) }
        while service.selectionGate == nil { await Task.yield() }
        var blue = DeviceLightingState.default
        blue.color = PresetColor.blue.rgb
        await viewModel.applyLighting(state: blue)
        let writesAfterApply = service.lightingColors.count
        service.selectionGate?.resume()
        service.selectionGate = nil
        _ = await selection.value
        try await Task.sleep(nanoseconds: 1_650_000_000)
        precondition(service.lightingColors.count == writesAfterApply,
                     "An older DPI operation must not overwrite a newer lighting edit")
        precondition(store.state(for: fingerprint).lighting.color == blue.color)
        service.delaySelection = false
        var green = DeviceLightingState.default
        green.color = PresetColor.green.rgb
        await viewModel.applyLighting(state: green, persist: false)
        precondition(service.lightingCommits.last == false, "Live frames must not write flash")
        precondition(store.state(for: fingerprint).lighting == green,
                     "Live colour must be the current state, not the previous saved effect")
        let writesAfterPreview = service.lightingColors.count
        try await Task.sleep(nanoseconds: 650_000_000)
        precondition(service.lightingColors.count == writesAfterPreview + 1)
        precondition(service.lightingCommits.last == true,
                     "The settled Live selection must be committed without an Apply click")
        let writesBeforeDPI = service.lightingCommits.count
        await viewModel.selectDPIProfile(2, previewColor: PresetColor.red.rgb)
        try await Task.sleep(nanoseconds: 1_650_000_000)
        precondition(service.lightingCommits.count == writesBeforeDPI && viewModel.reportedDPI?.activeProfile == 2,
                     "Selecting an onboard DPI level must preserve the device's existing frame bank")

        await viewModel.applyLighting(state: blue, persist: false)
        await viewModel.applyLighting(state: green, persist: false)
        let writesAfterLatestPreview = service.lightingColors.count
        try await Task.sleep(nanoseconds: 650_000_000)
        precondition(service.lightingColors.count == writesAfterLatestPreview + 1,
                     "Rapid previews must coalesce to one save")
        precondition(service.lightingColors.last == green.effectiveColor)

        await viewModel.applyLighting(state: blue, persist: false)
        await viewModel.applyDPIBatch(levels: DeviceDPIState.default.levels, activeProfile: 2)
        await viewModel.applyButtonAssignments([side])
        await viewModel.selectDPIProfile(2, previewColor: PresetColor.red.rgb)
        try await Task.sleep(nanoseconds: 700_000_000)
        precondition(service.lightingCommits.last == true && service.lightingColors.last == blue.effectiveColor,
                     "Editing DPI or buttons must not discard a pending lighting save")
        await viewModel.selectDPIProfile(3, previewColor: PresetColor.red.rgb)
        await viewModel.applyButtonAssignments([side])
        precondition(service.lightingColors.last == blue.effectiveColor,
                     "Restore the temporary DPI colour before committing other mouse settings")
        var breathing = green
        breathing.effect = .breathing
        breathing.includeHasteProbe = true
        await viewModel.applyLighting(state: breathing)
        precondition(service.directModes.last == false, "A static direct frame must not replace an animated effect")
        var spectrum = breathing
        spectrum.effect = .spectrum
        spectrum.brightness = 50
        spectrum.opacity = 128
        await viewModel.applyLighting(state: spectrum)
        precondition(service.brightnessValues.last == 25 && service.directModes.last == false &&
                     service.keepaliveCount == 0 && viewModel.wheelColour == .multicolour)

        await viewModel.applyLighting(state: blue, persist: false)
        await viewModel.setActiveDevice(fingerprint)
        let writesAfterSwitch = service.lightingColors.count
        try await Task.sleep(nanoseconds: 650_000_000)
        precondition(service.lightingColors.count == writesAfterSwitch,
                     "Pending saves must not reach a newly selected device")
        service.lightingError = .notPermitted
        let previousLighting = store.state(for: fingerprint).lighting
        let windowsBeforeControl = permissionWindows
        await viewModel.applyLighting(state: green, persist: false)
        precondition(store.state(for: fingerprint).lighting == previousLighting,
                     "Failed previews must not be recorded as applied")
        let probesAfterControlDenial = service.probeCount
        await viewModel.refresh()
        precondition(service.probeCount == probesAfterControlDenial && permissionWindows == windowsBeforeControl,
                     "A device-level refusal with a valid grant must wait for reconnection without requesting access")
        service.lightingError = nil
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.didWakeNotification, object: nil)
        try await waitUntil { viewModel.status == .connected && service.probeCount > probesAfterControlDenial }
        precondition(permissionWindows == windowsBeforeControl && store.state(for: fingerprint).lighting == previousLighting)

        let casts = [UInt32(11), 12].map { id in
            MicrophoneInfo(id: id, name: "HyperX QuadCast 2 S", manufacturer: "HyperX", uid: "mic-\(id)",
                           sampleRate: nil, inputStreamCount: 1, volumePercent: nil, isMuted: nil, isDefaultInput: false)
        }
        audio.microphones = casts
        await viewModel.refresh()
        await viewModel.applyQuadCast2SEffect(.default, for: casts[1])
        precondition(castService.effectWrites == 0, "Never apply an effect to an ambiguous controller")
        audio.microphones.removeFirst()
        await viewModel.refresh()
        await viewModel.applyQuadCast2SEffect(.default, for: casts[0])
        await viewModel.applyQuadCast2SEffect(.default, for: casts[1])
        precondition(castService.effectWrites == 1, "Only the attached microphone may control the remaining LampArray")

        viewModel.setPollInterval(.infinity)
        precondition(viewModel.pollInterval == 60)
        viewModel.stop()
        print("View-model lifecycle, SoloCast isolation and lighting cancellation tests passed")
    }
}
