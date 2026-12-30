import AppKit
import Combine
import Foundation

private final class SilentLogger: LoggerType {
    func log(_ level: LogLevel, _ channel: LogChannel, _ message: @autoclosure () -> String) {}
}

/// Atomic access to fake state shared by the test driver and service executors.
@propertyWrapper
private final class Locked<Value> {
    private let lock = NSLock()
    private var value: Value
    init(wrappedValue: Value) { value = wrappedValue }
    var wrappedValue: Value {
        get {
            lock.lock()
            defer { lock.unlock() }
            return value
        }
        set {
            lock.lock()
            defer { lock.unlock() }
            value = newValue
        }
        _modify {
            lock.lock()
            defer { lock.unlock() }
            yield &value
        }
    }
}

private final class FakeDeviceService: DeviceService {
    @Locked var fingerprint: DeviceFingerprint
    @Locked var devices: [DeviceFingerprint]
    @Locked var selections: [String?] = []
    @Locked var access: HIDAccessState = .granted
    @Locked var battery: BatteryState? = BatteryState(percent: 60, isCharging: false)
    @Locked var dpi: DeviceDPIState? = nil
    @Locked var wheelColour: WheelColour? = nil
    @Locked var snapshotError: HIDError? = nil
    @Locked var disconnectCount = 0
    @Locked var probeError: HIDError? = nil
    @Locked var hasteConnections: [String: HasteConnection] = [:]
    @Locked var connectionReads = 0
    @Locked var probeCount = 0
    @Locked var permissionRequests = 0
    @Locked var lightingColors: [RGBColor] = []
    @Locked var brightnessValues: [Int] = []
    @Locked var keepaliveCount = 0
    @Locked var lightingCommits: [Bool] = []
    @Locked var events: [String] = []
    @Locked var directModes: [Bool] = []
    @Locked var lightingError: HIDError? = nil
    @Locked var dpiError: HIDError? = nil
    @Locked var sentButtons: [ButtonAssignment] = []
    @Locked var selectionGate: CheckedContinuation<Void, Never>? = nil
    @Locked var delaySelection = false

    init(fingerprint: DeviceFingerprint) {
        self.fingerprint = fingerprint
        self.devices = [fingerprint]
    }
    func currentAccessState() -> HIDAccessState { access }
    func requestAccess() async -> HIDAccessState {
        permissionRequests += 1
        return access
    }
    func probe(linked: Bool?) async throws -> DeviceSnapshot {
        probeCount += 1
        if let probeError { throw probeError }
        return DeviceSnapshot(info: nil, battery: battery, error: snapshotError, dpi: dpi, wheelColour: wheelColour)
    }
    func availableDevices() -> [DeviceFingerprint] { devices }
    func hasteConnection(for fingerprint: DeviceFingerprint) async -> HasteConnection? {
        connectionReads += 1
        return hasteConnections[fingerprint.attachmentKey]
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
        events.append(persist ? "save" : "preview")
        lightingColors.append(color)
        brightnessValues.append(brightness)
        lightingCommits.append(persist)
        directModes.append(includeHasteProbe)
    }
    func applyDPIBatch(levels: [DPILevel], activeProfile: Int) async throws {}
    func selectDPIProfile(_ profile: Int) async throws {
        events.append("select")
        if let dpiError { throw dpiError }
        if delaySelection {
            await withCheckedContinuation { selectionGate = $0 }
        }
    }
    func sendHasteDirectFrame(_ color: RGBColor) async throws { keepaliveCount += 1 }
    func applyButtonAssignments(_ assignments: [ButtonAssignment]) async throws { events.append("buttons"); sentButtons = assignments }
    func diagnosticsCandidates() -> [DiagnosticsCandidate] { [] }
    func sendRawPacket(_ bytes: Data, to fingerprint: DeviceFingerprint, sendKind: ProfilePacket.SendKind,
                       receiveKind: ProfilePacket.ReceiveKind) async throws -> Data? { nil }
    func disconnect() async { disconnectCount += 1 }
}

private final class FakeAudioService: AudioService {
    @Locked var readFailures = 0
    @Locked var volumeWrites: [Float] = []
    @Locked var snapshots = 0
    @Locked var muteWrites: [(id: UInt32, action: MicrophoneMuteAction)] = []
    @Locked var acceptsMute = true
    @Locked var appliesMute = true
    @Locked var reportsSystemMute = true
    @Locked var microphones = [MicrophoneInfo(id: 7, name: "HyperX SoloCast", manufacturer: "HyperX",
        uid: "test-solocast", sampleRate: 96_000, inputStreamCount: 1,
        volumePercent: 75, isMuted: false, isDefaultInput: true,
        canSetMute: true, canSetVolume: true)]
    func connectedMicrophones() -> [MicrophoneInfo] {
        precondition(!Thread.isMainThread, "Device discovery must not stall the settings window")
        snapshots += 1
        return microphones
    }
    func soloCastHardwareMute(for uid: String) -> Bool? {
        precondition(!Thread.isMainThread, "Polling USB mute must leave the main thread available for input")
        if readFailures > 0 { readFailures -= 1; return nil }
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
    func setMicrophoneVolume(_ scalar: Float, for mic: MicrophoneInfo) -> Bool { volumeWrites.append(scalar); return true }
}

private final class FakeQuadCastService: QuadCast2SService {
    @Locked var effectWrites = 0
    @Locked var hardware: QuadCast2SHardwareState = .disconnected
    @Locked var operationError: HIDError? = nil
    func snapshot() async -> QuadCast2SHardwareState { hardware }
    func applyLightingEffect(_ configuration: QuadCast2SEffectConfiguration) async throws {
        effectWrites += 1
        if let operationError { throw operationError }
    }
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
        audio.readFailures = 1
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

    private static func waitUntil(file: StaticString = #fileID, line: UInt = #line, _ condition: () -> Bool) async throws {
        for _ in 0..<150 {
            if condition() { return }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        preconditionFailure("Timed out waiting for an automatic device refresh", file: file, line: line)
    }

    static func run(fingerprint: DeviceFingerprint, soloCast: DeviceFingerprint,
                    unrelated: DeviceFingerprint) async throws {
        let suite = "MacGenuity.Tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        try await checkSleepingBattery(fingerprint)
        try await checkMouseIdentity(fingerprint)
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
        precondition(!viewModel.registry.supportsMouseControls(input), "An input endpoint cannot receive control reports")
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
        var reportedOnSwitch: DeviceDPIState?
        let switchObserver = NotificationCenter.default.publisher(for: .deviceDidChange).sink { _ in
            reportedOnSwitch = viewModel.reportedDPI
        }
        await viewModel.refresh()
        switchObserver.cancel()
        precondition(reportedOnSwitch == service.dpi, "Device editors received the switch before the DPI snapshot")
        precondition(viewModel.battery?.percent == 60)
        precondition(viewModel.reportedDPI?.activeProfile == 3 && viewModel.wheelColour == .multicolour)
        precondition(viewModel.selectedDeviceKey == fingerprint.stableKey)
        precondition(service.permissionRequests == 1 && permissionWindows == 1)
        precondition(viewModel.status == .connected, "Vendor control must work if its own open succeeds")
        let primary = ButtonAssignment(button: .left, action: .mouseButton(.right))
        let side = ButtonAssignment(button: .sideBack, action: .media(.mute))
        store.update(fingerprint) { $0.buttons = DeviceButtonState(assignments: [primary]) }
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
        NotificationCenter.default.post(name: .microphoneStateChanged, object: nil)
        try await waitUntil { viewModel.microphones.first?.uid == audio.microphones[0].uid }
        let beforeVolume = audio.snapshots
        for percent in 1...50 { viewModel.setMicrophoneVolume(percent, for: audio.microphones[0]) }
        try await waitUntil { audio.volumeWrites.last == 0.5 }
        precondition(audio.volumeWrites.count == 1 && audio.snapshots <= beforeVolume + 1)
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
        let reads = service.connectionReads
        let deniedProbes = service.probeCount
        await viewModel.refresh()
        precondition(service.connectionReads == reads, "Denied receiver was reopened")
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
        await viewModel.waitForPendingLighting()
        precondition(service.lightingColors.count == writesBeforeSwitch,
                     "Switching devices must cancel delayed lighting restoration")

        service.delaySelection = true
        let selection = Task { await viewModel.selectDPIProfile(2, previewColor: PresetColor.red.rgb) }
        try await waitUntil { service.selectionGate != nil }
        var blue = DeviceLightingState.default
        blue.color = PresetColor.blue.rgb
        await viewModel.applyLighting(state: blue)
        let writesAfterApply = service.lightingColors.count
        service.selectionGate?.resume()
        service.selectionGate = nil
        _ = await selection.value
        await viewModel.waitForPendingLighting()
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
        await viewModel.waitForPendingLighting()
        precondition(service.lightingColors.count == writesAfterPreview + 1)
        precondition(service.lightingCommits.last == true,
                     "The settled Live selection must be committed without an Apply click")
        let writesBeforeDPI = service.lightingCommits.count
        await viewModel.selectDPIProfile(2, previewColor: PresetColor.red.rgb)
        await viewModel.waitForPendingLighting()
        precondition(service.lightingCommits.count == writesBeforeDPI && viewModel.reportedDPI?.activeProfile == 2,
                     "Selecting an onboard DPI level must preserve the device's existing frame bank")

        await viewModel.applyLighting(state: blue, persist: false)
        await viewModel.applyLighting(state: green, persist: false)
        let writesAfterLatestPreview = service.lightingColors.count
        await viewModel.waitForPendingLighting()
        precondition(service.lightingColors.count == writesAfterLatestPreview + 1,
                     "Rapid previews must coalesce to one save")
        precondition(service.lightingColors.last == green.effectiveColor)

        await viewModel.applyLighting(state: blue, persist: false)
        await viewModel.applyDPIBatch(levels: DeviceDPIState.default.levels, activeProfile: 2)
        await viewModel.applyButtonAssignments([side])
        await viewModel.selectDPIProfile(2, previewColor: PresetColor.red.rgb)
        await viewModel.waitForPendingLighting()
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
        await viewModel.waitForPendingLighting()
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

        service.devices = [otherMouse, fingerprint]
        await viewModel.setActiveDevice(otherMouse)
        await viewModel.applyLighting(state: blue)
        let flashStart = service.lightingColors.count
        await viewModel.selectDPIProfile(3, previewColor: PresetColor.green.rgb)
        precondition(service.lightingColors.count == flashStart + 1 && service.lightingCommits.last == false)
        await viewModel.applyButtonAssignments([side])
        precondition(Array(service.lightingColors.suffix(2)) == [PresetColor.green.rgb, blue.effectiveColor])
        precondition(Array(service.events.suffix(4)) == ["select", "preview", "preview", "buttons"])
        await viewModel.selectDPIProfile(2, previewColor: PresetColor.red.rgb)
        await viewModel.waitForPendingLighting()
        precondition(Array(service.lightingColors.suffix(2)) == [PresetColor.red.rgb, blue.effectiveColor])
        await viewModel.selectDPIProfile(2, previewColor: PresetColor.red.rgb)
        let duringFlash = service.lightingColors.count
        await viewModel.setActiveDevice(fingerprint)
        await viewModel.waitForPendingLighting()
        precondition(service.lightingColors.count == duringFlash)
        await viewModel.setActiveDevice(otherMouse)
        service.delaySelection = true
        let delayed = Task { await viewModel.selectDPIProfile(2, previewColor: PresetColor.red.rgb) }
        try await waitUntil { service.selectionGate != nil }
        await viewModel.applyLighting(state: green)
        let edits = service.events
        service.selectionGate?.resume()
        service.selectionGate = nil
        service.delaySelection = false
        _ = await delayed.value
        await viewModel.waitForPendingLighting()
        precondition(service.events == edits && service.lightingColors.last == green.effectiveColor)
        await viewModel.setActiveDevice(fingerprint)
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

        var wave = QuadCast2SEffectConfiguration.default
        wave.kind = .wave
        castService.hardware = QuadCast2SHardwareState(isConnected: true, hasLightingInterface: true,
            isAnimating: true, lampCount: 108, maximumFramesPerSecond: 30, lightingMode: .hostEffect, errorMessage: nil)
        await viewModel.applyQuadCast2SEffect(wave, for: casts[1])
        let success = viewModel.quadCast2SControlMessage
        castService.hardware = QuadCast2SHardwareState(isConnected: true, hasLightingInterface: true,
            isAnimating: false, lampCount: 108, maximumFramesPerSecond: 30, lightingMode: .autonomous,
            errorMessage: "Animation interrupted")
        NotificationCenter.default.post(name: .quadCastAnimationStopped, object: castService)
        try await waitUntil { viewModel.quadCast2SControlMessage != success }
        precondition(!viewModel.quadCast2SState.isAnimating && viewModel.quadCast2SState.lightingMode == .autonomous)
        precondition(viewModel.quadCast2SState.errorMessage != nil)
        precondition(viewModel.quadCast2SLightingPreference(for: casts[1]).mode == .autonomous)
        castService.hardware = QuadCast2SHardwareState(isConnected: true, hasLightingInterface: true,
            isAnimating: false, lampCount: 108, maximumFramesPerSecond: 30, lightingMode: nil,
            errorMessage: "Recovery failed")
        castService.operationError = .readTimeout
        await viewModel.applyQuadCast2SEffect(wave, for: casts[1])
        precondition(viewModel.quadCast2SState.lightingMode == nil)
        precondition(viewModel.quadCast2SControlMessage != nil && viewModel.quadCast2SControlMessage != success)
        precondition(viewModel.quadCast2SLightingPreference(for: casts[1]).mode == .autonomous)
        castService.operationError = nil
        castService.hardware = QuadCast2SHardwareState(isConnected: true, hasLightingInterface: true,
            isAnimating: false, lampCount: 108, maximumFramesPerSecond: 30, lightingMode: .hostEffect, errorMessage: nil)
        await viewModel.stopQuadCast2SEffect()
        precondition(viewModel.quadCast2SState.lightingMode == .hostEffect && !viewModel.quadCast2SState.isAnimating)
        precondition(viewModel.quadCast2SControlMessage != nil && viewModel.quadCast2SState.errorMessage == nil)
        let beforeReschedule = service.probeCount
        let beforeDisconnect = service.disconnectCount
        viewModel.setPollInterval(15)
        try await waitUntil { service.probeCount > beforeReschedule }
        precondition(service.disconnectCount == beforeDisconnect)
        viewModel.setPollInterval(.infinity)
        precondition(viewModel.pollInterval == 60)
        viewModel.stop()
        print("View-model lifecycle, SoloCast isolation and lighting cancellation tests passed")
    }
}

private extension ViewModelTests {
    static func checkSleepingBattery(_ mouse: DeviceFingerprint) async throws {
        let suite = "SleepingMouse.\(UUID())"
        let db = UserDefaults(suiteName: suite)!
        defer { db.removePersistentDomain(forName: suite) }
        let hid = FakeDeviceService(fingerprint: mouse)
        let history = BatteryHistory(defaults: db, logger: SilentLogger())
        let vm = DeviceViewModel(deviceService: hid, audioService: FakeAudioService(),
            quadCast2SService: FakeQuadCastService(), history: history, sleepingBatteryLifetime: 0.4,
            presetStore: PresetStore(defaults: db), deviceStates: DeviceStateStore(defaults: db),
            quadCast2SStates: QuadCast2SStateStore(defaults: db), logger: SilentLogger())
        hid.battery = BatteryState(percent: 64, isCharging: true)
        await vm.refresh()
        let samples = history.samples
        precondition(vm.menuBarBattery == hid.battery)
        hid.battery = nil
        hid.snapshotError = .mouseAsleep
        for _ in 0..<3 {
            await vm.refresh()
            precondition(vm.mouseAsleep && vm.battery == nil && vm.lastUpdate == nil)
            precondition(vm.menuBarBattery == BatteryState(percent: 64, isCharging: false))
            precondition(history.samples == samples)
        }
        try await waitUntil { vm.menuBarBattery == nil }
        await vm.refresh()
        precondition(vm.menuBarBattery == nil, "Sleeping polls must not revive expired data")
        hid.snapshotError = nil
        hid.battery = BatteryState(percent: 46, isCharging: false)
        await vm.refresh()
        precondition(vm.menuBarBattery == hid.battery)
        hid.battery = nil
        hid.snapshotError = .mouseAsleep
        await vm.refresh()
        precondition(vm.menuBarBattery?.percent == 46)
        hid.snapshotError = nil
        hid.battery = BatteryState(percent: 43, isCharging: false)
        await vm.refresh()
        precondition(vm.sleepingBattery == nil && vm.menuBarBattery == hid.battery)
        hid.battery = nil
        hid.snapshotError = .mouseAsleep
        await vm.refresh()
        hid.devices = []
        await vm.refresh()
        precondition(vm.menuBarBattery == nil)
        hid.devices = [mouse]
        await vm.refresh()
        precondition(vm.mouseAsleep && vm.menuBarBattery == nil, "Never reuse a detached receiver's reading")
    }

    static func checkMouseIdentity(_ mouse: DeviceFingerprint) async throws {
        let suite = "Identity.\(UUID())"
        let db = UserDefaults(suiteName: suite)!
        defer { db.removePersistentDomain(forName: suite) }
        let hid = FakeDeviceService(fingerprint: mouse)
        let store = DeviceStateStore(defaults: db)
        let log = SilentLogger()
        let history = BatteryHistory(defaults: db, logger: log)
        let vm = DeviceViewModel(deviceService: hid, audioService: FakeAudioService(),
            quadCast2SService: FakeQuadCastService(), history: history, presetStore: PresetStore(defaults: db),
            deviceStates: store, quadCast2SStates: QuadCast2SStateStore(defaults: db), logger: log)
        let cable = DeviceFingerprint(vendorID: mouse.vendorID, productID: 0x048E,
            product: mouse.product, usagePage: mouse.usagePage, usage: mouse.usage,
            maxInput: 64, maxOutput: 64, maxFeature: 0, registryEntryID: 40, locationID: 456)
        let a = HasteConnection(identifier: Data([2, 2, 1, 2, 3, 4, 1, 0]), isLinked: true)
        let b = HasteConnection(identifier: Data([2, 2, 4, 3, 2, 1, 1, 0]), isLinked: true)
        hid.hasteConnections = [mouse.attachmentKey: a, cable.attachmentKey: b]
        vm.start()
        defer { vm.stop() }
        try await waitUntil { vm.status == .connected }
        var blue = DeviceLightingState.default
        blue.color = PresetColor.blue.rgb
        blue.brightness = 32
        await vm.applyLighting(state: blue)
        hid.devices = [cable]
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.didWakeNotification, object: nil)
        try await waitUntil { hid.disconnectCount == 1 && (vm.status == .disconnected || vm.activeProfile?.fingerprint == cable) }
        precondition(vm.activeProfile == nil && vm.selectedDevice == mouse, "Wake selected a known different Haste")
        hid.devices = []
        await vm.refresh()
        hid.devices = [cable, mouse]
        await vm.refresh()
        precondition(vm.activeProfile?.fingerprint == mouse)
        hid.devices = [cable]
        hid.hasteConnections[cable.attachmentKey] = a
        hid.battery = BatteryState(percent: 50, isCharging: false)
        await vm.refresh()
        precondition(vm.currentDeviceState.lighting == blue && history.samples.map(\.percent) == [60, 50])
        hid.hasteConnections[mouse.attachmentKey] = b
        hid.devices = [mouse]
        await vm.setActiveDevice(mouse)
        precondition(vm.currentDeviceState.lighting == .default && history.samples.map(\.percent) == [50])
        history.record(percent: 30, isCharging: false, at: Date().addingTimeInterval(-40_000))
        hid.battery = nil
        await vm.refresh()
        precondition(history.samples.isEmpty, "A refresh without a battery reading kept an expired sample")
        let eventsBeforeSelection = hid.events
        let fifth = await vm.selectDPIProfile(5, previewColor: PresetColor.white.rgb)
        precondition(!fifth && vm.currentDeviceState.dpi.activeProfile != 5 && hid.events == eventsBeforeSelection)
        await vm.applyLighting(state: blue, persist: false)
        precondition(vm.currentDeviceState.lighting == blue)
        hid.lightingError = .readTimeout
        try await waitUntil { vm.lightingMessage?.contains("failed") == true }
        precondition(vm.currentDeviceState.lighting == .default)
        let reopened = DeviceStateStore(defaults: db)
        reopened.select(mouse, hasteID: b.identifier)
        precondition(reopened.state(for: mouse).lighting == .default)
        reopened.select(mouse, hasteID: a.identifier)
        precondition(reopened.state(for: mouse).lighting == blue)
    }
}
