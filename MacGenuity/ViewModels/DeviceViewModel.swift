//
//  DeviceViewModel.swift
//  MacGenuity
//
//  Owns the published state observed by the menu bar UI. @MainActor.
//  Heavy work runs in the actor-isolated `DeviceService`.
//

import AppKit
import Combine
import Foundation
import SwiftUI

@MainActor
final class DeviceViewModel: ObservableObject {
    @Published private(set) var status: MouseStatus = .unknown
    @Published private(set) var info: MouseInfo?
    @Published private(set) var battery: BatteryState?
    @Published private(set) var sleepingBattery: BatteryState?
    var menuBarBattery: BatteryState? { battery ?? sleepingBattery }
    private let sleepingBatteryLifetime: TimeInterval
    private var batteryExpiryTask: Task<Void, Never>?
    @Published private(set) var reportedDPI: DeviceDPIState?
    @Published private(set) var wheelColour: WheelColour?
    @Published private(set) var mouseAsleep = false
    @Published private(set) var lastUpdate: Date?
    @Published private(set) var lastError: String?
    @Published private(set) var microphones: [MicrophoneInfo] = []
    @Published private(set) var microphoneMessages: [UInt32: String] = [:]
    @Published private(set) var lightingMessage: String?
    @Published private(set) var dpiMessage: String?
    @Published private(set) var buttonsMessage: String?
    @Published private(set) var quadCast2SState: QuadCast2SHardwareState = .disconnected
    @Published private(set) var quadCast2SControlMessage: String?
    @Published private(set) var accessState: HIDAccessState = .unknown
    @Published private(set) var activeProfile: ActiveProfileSnapshot?
    /// Representative HID attachments, including idle receivers shown in Diagnostics.
    @Published private(set) var availableDevices: [DeviceFingerprint] = []
    @Published private(set) var configurableDevices: [DeviceFingerprint] = []
    @Published private(set) var hasteDeviceIDs: [String: Data] = [:]

    /// The mouse currently targeted for control, including while connecting.
    @Published private(set) var selectedDevice: DeviceFingerprint?
    var selectedDeviceKey: String? { selectedDevice?.stableKey }

    private let minimumPollInterval: TimeInterval = 15
    private(set) var pollInterval: TimeInterval = 60

    let registry: ProfileRegistry
    let deviceService: DeviceService
    private let microphoneIO: MicrophoneIO
    let quadCast2SService: QuadCast2SService
    let history: BatteryHistory
    let presetStore: PresetStore
    let deviceStates: DeviceStateStore
    let quadCast2SStates: QuadCast2SStateStore
    let notifier: Notifier
    private let logger: LoggerType
    private weak var settings: AppSettings?

    var showInputMonitoringHelp: (() -> Void)?
    private var requestedInputMonitoring = false
    private var deniedHaste: [String: HIDAccessState] = [:]
    private var deniedAccessState: HIDAccessState?
    private var hidObserver: AnyCancellable?
    private var wakeObserver: AnyCancellable?
    private var wakeTask: Task<Void, Never>?
    private var pollTask: Task<Void, Never>?
    private var keepaliveTask: Task<Void, Never>?
    private var lightingSaveTask: Task<Void, Never>?
    private var lightingWriteInFlight = false
    private var microphoneObserver: AnyCancellable?
    private var castRevision: UInt64 = 0
    private var castSnapshotRevision: UInt64 = 0
    private var animationObserver: AnyCancellable?
    private var pendingVolumes: [String: (percent: Int, device: MicrophoneInfo)] = [:]
    private var volumeTasks: [String: Task<Void, Never>] = [:]
    private var microphoneReadRevision: UInt64 = 0
    /// Restores the previous lighting state after a DPI profile colour flash.
    /// Cancellable so rapid radio clicks coalesce into one final restore.
    private var dpiPreviewRestoreTask: Task<Void, Never>?
    private var dpiFlashRestoreState: DeviceLightingState?
    private var dpiSelectionRevision: UInt64 = 0

    /// Last fingerprint we've seen connected. Used to detect device-switch
    /// events and reload per-device state.
    private var lastFingerprintKey: String?
    private var selectedHasteID: Data?
    private var observedHasteIDs: [String: Data] = [:]
    private var selectionGeneration: UInt64 = 0
    private var lightingGeneration: UInt64 = 0
    private var isRefreshing = false
    private var refreshPending = false

    init(deviceService: DeviceService? = nil,
         registry: ProfileRegistry = .shared,
         audioService: AudioService? = nil,
         quadCast2SService: QuadCast2SService? = nil,
         history: BatteryHistory? = nil,
         sleepingBatteryLifetime: TimeInterval = 2 * 60 * 60,
         presetStore: PresetStore? = nil,
         deviceStates: DeviceStateStore? = nil,
         quadCast2SStates: QuadCast2SStateStore? = nil,
         notifier: Notifier? = nil,
         logger: LoggerType = FileLogger.shared)
    {
        self.registry = registry
        self.deviceService = deviceService ?? HyperXDeviceService(registry: registry)
        self.microphoneIO = MicrophoneIO(audioService ?? CoreAudioMicrophoneService())
        self.quadCast2SService = quadCast2SService ?? QuadCast2SHardwareService()
        self.history = history ?? BatteryHistory()
        self.sleepingBatteryLifetime = sleepingBatteryLifetime
        self.presetStore = presetStore ?? PresetStore()
        self.deviceStates = deviceStates ?? DeviceStateStore()
        self.quadCast2SStates = quadCast2SStates ?? QuadCast2SStateStore()
        self.notifier = notifier ?? Notifier.shared
        self.logger = logger
        self.accessState = self.deviceService.currentAccessState()

        microphoneObserver = NotificationCenter.default.publisher(for: .microphoneStateChanged)
            .debounce(for: .milliseconds(60), scheduler: RunLoop.main)
            .sink { [weak self] _ in Task { @MainActor in await self?.refreshMicrophones() } }
        animationObserver = NotificationCenter.default.publisher(for: .quadCastAnimationStopped)
            .sink { [weak self] note in
                Task { @MainActor in
                    guard let self, note.object as AnyObject? === self.quadCast2SService else { return }
                    await self.refreshQuadCast2S()
                }
            }
    }

    /// State for the currently active device, or default if none.
    var currentDeviceState: DeviceState {
        guard let fp = activeProfile?.fingerprint else { return .default }
        return deviceStates.state(for: fp)
    }

    func attach(settings: AppSettings) {
        self.settings = settings
    }

    // MARK: - Lifecycle

    func start() {
        guard pollTask == nil else { return }
        logger.info(.app, "DeviceViewModel started")
        // Composite receivers publish several HID interfaces during one attachment.
        hidObserver = NotificationCenter.default.publisher(for: .hidDevicesChanged)
            .debounce(for: .milliseconds(200), scheduler: RunLoop.main)
            .sink { [weak self] _ in
                Task { @MainActor in await self?.refresh() }
            }
        wakeObserver = NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didWakeNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refreshAfterWake() }
        schedulePolling()
    }

    private func schedulePolling() {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            while !Task.isCancelled, self != nil {
                await self?.refresh()
                let interval = self?.pollInterval ?? 60
                try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
            }
        }
    }

    func stop() {
        hidObserver = nil
        wakeObserver = nil
        wakeTask?.cancel(); wakeTask = nil
        selectionGeneration &+= 1
        refreshPending = false
        pollTask?.cancel(); pollTask = nil
        clearSleepingBattery()
        cancelLightingTasks()
        for task in volumeTasks.values { task.cancel() }
        volumeTasks.removeAll()
        pendingVolumes.removeAll()
        let service = deviceService
        let castService = quadCast2SService
        Task {
            await service.disconnect()
            await castService.stopLightingEffect()
        }
        logger.info(.app, "DeviceViewModel stopped")
    }

    func setPollInterval(_ interval: TimeInterval) {
        let next = interval.isFinite ? min(900, max(minimumPollInterval, interval)) : 60
        guard next != pollInterval else { return }
        pollInterval = next
        if pollTask != nil { schedulePolling() }
        logger.info(.app, "pollInterval=\(pollInterval)")
    }

    // MARK: - Permission

    private func handleAccessDenied(_ checkedState: HIDAccessState? = nil) async {
        let state = checkedState ?? deviceService.currentAccessState()
        guard deniedAccessState != state else { return }
        // Discard results still in flight for the connection that lost access.
        selectionGeneration &+= 1
        let generation = selectionGeneration
        accessState = state
        deniedAccessState = state
        if let selectedDevice, selectedDevice.isPulsefireHasteWireless {
            deniedHaste[selectedDevice.attachmentKey] = state
        }
        clearDeviceState()
        if accessState == .granted {
            let message = String(localized: "macOS denied access to the device. Reconnect it and try again.")
            lastError = message
            status = .error(message)
            return
        }

        let shouldShowHelp = status != .permissionRequired
        status = .permissionRequired
        lastError = PermissionError.inputMonitoringDenied.errorDescription
        if accessState == .unknown && !requestedInputMonitoring {
            requestedInputMonitoring = true
            let result = await deviceService.requestAccess()
            guard generation == selectionGeneration else { return }
            accessState = result
            if result == .granted {
                deniedAccessState = nil
                await refresh()
                return
            }
            deniedAccessState = result
        }

        if shouldShowHelp { showInputMonitoringHelp?() }
    }

    // MARK: - Refresh

    private func refreshAfterWake() {
        wakeTask?.cancel()
        selectionGeneration &+= 1
        clearDeviceState()
        deniedAccessState = nil
        deniedHaste.removeAll()
        if status != .permissionRequired { status = .unknown }
        wakeTask = Task {
            // The USB identity may survive sleep even when its open handle is stale.
            guard !Task.isCancelled else { return }
            await deviceService.disconnect()
            for delay in [1, 2, 4] {
                guard !Task.isCancelled else { return }
                await refresh()
                guard !Task.isCancelled else { return }
                if (status == .connected && !mouseAsleep) || deniedAccessState != nil {
                    wakeTask = nil
                    return
                }
                try? await Task.sleep(for: .seconds(delay))
            }
            guard !Task.isCancelled else { return }
            // On the final scan, allow normal fallback to a different mouse.
            wakeTask = nil
            await refresh()
        }
    }

    func refresh() async {
        guard !isRefreshing else {
            refreshPending = true
            return
        }
        isRefreshing = true
        defer { isRefreshing = false }
        repeat {
            refreshPending = false
            await refreshOnce()
        } while refreshPending
    }

    private func refreshMicrophones() async {
        publishMicrophones(await microphoneIO.snapshot())
    }

    @discardableResult
    private func publishMicrophones(_ snapshot: MicrophoneIO.Snapshot) -> Bool {
        guard snapshot.revision > microphoneReadRevision else { return false }
        microphoneReadRevision = snapshot.revision
        let connected = snapshot.devices
        guard microphones != connected else { return true }
        microphoneMessages = microphoneMessages.filter { id, _ in
            guard let previous = microphones.first(where: { $0.id == id }) else { return false }
            return connected.contains(previous)
        }
        microphones = connected
        return true
    }

    private func refreshOnce() async {
        var generation = selectionGeneration
        history.refreshWindow()
        async let audioRefresh: Void = refreshMicrophones()
        // Enumeration can block in IOKit; run it on the service actor.
        let devices = await deviceService.availableDevices()
        guard generation == selectionGeneration else { return }
        let haste = devices.filter { $0.isPulsefireHasteWireless && registry.supportsMouseControls($0) }
        var connections: [String: HasteConnection] = [:]
        let access = deviceService.currentAccessState()
        let attached = Set(haste.map(\.attachmentKey))
        deniedHaste = deniedHaste.filter { $0.value == access && attached.contains($0.key) }
        for device in haste {
            let key = device.attachmentKey
            guard deniedHaste[key] == nil else { continue }
            do {
                connections[key] = try await deviceService.hasteConnection(for: device)
            } catch HIDError.notPermitted {
                guard generation == selectionGeneration else { return }
                deniedHaste[key] = access
            } catch {
                logger.debug(.hid, "Haste link unavailable: \(error.localizedDescription)")
            }
            guard generation == selectionGeneration else { return }
        }
        let previousHasteID = selectedHasteID
        let (selectable, identifiers) = devicesForConfiguration(from: devices, haste: haste, connections: connections)
        if devices != availableDevices {
            deviceStates.setConnectedDevices(devices, identified: Set(identifiers.keys))
            availableDevices = devices
        }
        if identifiers != hasteDeviceIDs { hasteDeviceIDs = identifiers }
        if selectable != configurableDevices { configurableDevices = selectable }

        let candidates = selectable.filter(registry.supportsMouseControls)
        var mouse = previousHasteID.flatMap { id in
            candidates.first { identifiers[$0.attachmentKey] == id }
        }
        if mouse == nil {
            mouse = candidates.first { selectedDevice?.matchesAttachment($0) == true }
                ?? candidates.first { $0.stableKey == selectedDeviceKey }
            if wakeTask != nil, let previousHasteID, let candidate = mouse,
               let id = observedHasteIDs[candidate.attachmentKey], id != previousHasteID {
                mouse = nil
            }
        }
        if mouse == nil, wakeTask == nil, let selectedDevice, selectedDevice.isPulsefireHasteWireless {
            let alternates = candidates.filter(\.isPulsefireHasteWireless)
            if alternates.count == 1, let alternate = alternates.first,
               selectedDevice.isWiredPulsefireHaste != alternate.isWiredPulsefireHaste,
               previousHasteID == nil || identifiers[alternate.attachmentKey] == nil {
                mouse = alternate
            }
        }
        // While USB resumes, keep the user's target even if another receiver appears first.
        let waitingForReceiver = wakeTask != nil && selectedDevice != nil && mouse == nil
        if !waitingForReceiver {
            mouse = mouse ?? candidates.first
            // A protected input interface may be the only one visible before consent.
            // It may trigger the permission UI, never a write or a protocol probe.
            if mouse == nil, access != .granted {
                mouse = selectable.first { !$0.isVendorControlInterface && DefaultHyperXProfile.recognizesMouse($0) }
            }
        }
        let identity = mouse.flatMap { identifiers[$0.attachmentKey] }
        if !waitingForReceiver && (mouse != selectedDevice || identity != selectedHasteID) {
            beginSelection(mouse)
            generation = selectionGeneration
            await deviceService.setActiveDevice(mouse)
            guard generation == selectionGeneration else { return }
        }

        accessState = deviceService.currentAccessState()

        // QuadCast 2 S lighting and polar status live on dedicated
        // non-keyboard HID interfaces. They remain accessible when macOS
        // denies Input Monitoring to the generic mouse/keyboard transport,
        // so refresh them before applying that transport's permission gate.
        await audioRefresh
        guard generation == selectionGeneration else { return }
        if microphones.contains(where: { $0.isQuadCast2S }) {
            await refreshQuadCast2S()
        } else {
            castSnapshotRevision &+= 1
            castRevision &+= 1
            quadCast2SState = .disconnected
            quadCast2SControlMessage = nil
        }

        guard generation == selectionGeneration else { return }
        guard let mouse else {
            clearDeviceState()
            status = .disconnected
            lastError = nil
            return
        }
        guard deniedAccessState != accessState else { return }
        deniedAccessState = nil
        if deniedHaste[mouse.attachmentKey] == accessState || (!mouse.isVendorControlInterface && accessState != .granted) {
            await handleAccessDenied(accessState)
            return
        }

        do {
            let dpiRevision = dpiSelectionRevision
            let lightingRevision = lightingGeneration
            let snapshot = try await deviceService.probe(linked: connections[mouse.attachmentKey]?.isLinked)
            guard let profile = await deviceService.snapshotProfile() else { throw HIDError.deviceNotFound }
            guard generation == selectionGeneration else { return }
            let newKey = profile.fingerprint.preferenceKey(hasteID: selectedHasteID)
            if activeProfile != profile { activeProfile = profile }

            // Detect device-switch and CLEAR cached state. Without this,
            // unplugging a Pulsefire while a QuadCast remains attached
            // would leave the mouse's stale battery glyph in the menu
            // bar — the new active profile (QuadCast) has no battery
            // capability and its probe returns nil battery, but the
            // previous `self.battery` was never reset.
            let switched = newKey != lastFingerprintKey
            if switched {
                cancelLightingTasks()
                clearSleepingBattery()
                self.info = nil
                self.battery = nil
                self.reportedDPI = nil
                self.wheelColour = nil
                self.lastError = nil
                self.lastUpdate = nil
                logger.info(.app, "device switched to \(profile.fingerprint.modelInterfaceKey) session=\(selectionGeneration)")
                lastFingerprintKey = newKey
            }
            let asleep = snapshot.error == .mouseAsleep
            if asleep && snapshot.battery == nil && profile.capabilities.contains(.battery) {
                retainSleepingBattery()
            } else {
                clearSleepingBattery()
            }
            if mouseAsleep != asleep { mouseAsleep = asleep }
            if mouse.isPulsefireHasteWireless {
                if dpiRevision == dpiSelectionRevision, reportedDPI != snapshot.dpi {
                    reportedDPI = snapshot.dpi
                }
                if switched || lightingRevision == lightingGeneration,
                   !lightingWriteInFlight, wheelColour != snapshot.wheelColour {
                    wheelColour = snapshot.wheelColour
                }
            }
            if let newInfo = snapshot.info { self.info = newInfo }
            // Subscribers hydrate synchronously and must see this device's readback.
            if switched {
                NotificationCenter.default.post(
                    name: .deviceDidChange, object: nil,
                    userInfo: ["fingerprint": profile.fingerprint]
                )
            }
            if let battery = snapshot.battery {
                self.battery = battery
                self.lastUpdate = Date()
                history.record(percent: battery.percent, isCharging: battery.isCharging)
                if let settings, settings.lowBatteryWarningEnabled {
                    await notifier.notifyLowBatteryIfNeeded(
                        percent: battery.percent,
                        threshold: settings.lowBatteryThreshold,
                        isCharging: battery.isCharging,
                        deviceName: info?.displayName ?? mouse.product, deviceKey: newKey
                    )
                    guard generation == selectionGeneration else { return }
                }
            } else {
                // Defensive: if the active profile genuinely has no
                // battery capability (a microphone, say), make sure the
                // UI doesn't keep a stale value across a refresh.
                self.battery = nil
                self.lastUpdate = nil
            }
            self.lastError = snapshot.error?.errorDescription

            if asleep || snapshot.battery != nil || snapshot.info != nil {
                self.status = .connected
            } else if let error = snapshot.error {
                self.status = .error(error.localizedDescription)
            } else {
                self.status = .connected
            }
        } catch HIDError.notPermitted {
            guard generation == selectionGeneration else { return }
            await handleAccessDenied()
        } catch HIDError.deviceNotFound {
            guard generation == selectionGeneration else { return }
            clearDeviceState()
            self.status = .disconnected
            self.lastError = nil
            self.info = nil
            self.battery = nil
            self.activeProfile = nil
            lastFingerprintKey = nil
        } catch {
            guard generation == selectionGeneration else { return }
            clearDeviceState()
            self.status = .error(error.localizedDescription)
            self.lastError = error.localizedDescription
        }
    }

    private func devicesForConfiguration(from devices: [DeviceFingerprint], haste: [DeviceFingerprint],
                                         connections: [String: HasteConnection]) -> ([DeviceFingerprint], [String: Data]) {
        let attached = Set(haste.map(\.attachmentKey))
        observedHasteIDs = observedHasteIDs.filter { attached.contains($0.key) }
        var identifiers: [String: Data] = [:]
        for device in haste {
            let key = device.attachmentKey
            let connection = connections[key]
            if let identifier = connection?.identifier { observedHasteIDs[key] = identifier }
            // An idle receiver cannot forward the identifier read. Reuse its last reply while it stays attached.
            identifiers[key] = observedHasteIDs[key]
        }

        let wiredIDs = Set(haste.filter(\.isWiredPulsefireHaste).compactMap { identifiers[$0.attachmentKey] })
        let hiddenReceivers = haste.filter { device in
            guard !device.isWiredPulsefireHaste else { return false }
            let key = device.attachmentKey
            if let identifier = identifiers[key] { return wiredIDs.contains(identifier) }
            // On first launch, an unlinked receiver has no mouse to list alongside a responding cable.
            return haste.count == 2 && !wiredIDs.isEmpty && connections[key]?.isLinked == false
        }
        let selectable = devices.filter { !hiddenReceivers.contains($0) }
        let groups = Dictionary(grouping: selectable.compactMap { identifiers[$0.attachmentKey] }, by: { $0 })
        let uniqueIDs = identifiers.filter { groups[$0.value]?.count == 1 }
        return (selectable, uniqueIDs)
    }

    private func cancelLightingTasks() {
        if let selectedDevice { deviceStates.previewLighting(nil, for: selectedDevice) }
        lightingGeneration &+= 1
        lightingWriteInFlight = false
        dpiFlashRestoreState = nil
        keepaliveTask?.cancel(); keepaliveTask = nil
        lightingSaveTask?.cancel(); lightingSaveTask = nil
        dpiPreviewRestoreTask?.cancel(); dpiPreviewRestoreTask = nil
    }

    // A sleeping receiver provides no fresh reading. Never extend the deadline on a poll,
    // replay a charging indication, or feed cached data into history and notifications.
    private func retainSleepingBattery() {
        guard let battery, let lastUpdate else { return }
        let remaining = sleepingBatteryLifetime - max(0, Date().timeIntervalSince(lastUpdate))
        guard remaining > 0 else { return }
        sleepingBattery = BatteryState(percent: battery.percent, isCharging: false)
        batteryExpiryTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(remaining)) } catch { return }
            guard !Task.isCancelled else { return }
            self?.sleepingBattery = nil
            self?.batteryExpiryTask = nil
        }
    }

    private func clearSleepingBattery() {
        batteryExpiryTask?.cancel()
        batteryExpiryTask = nil
        if sleepingBattery != nil { sleepingBattery = nil }
    }

    private func clearDeviceState() {
        clearSleepingBattery()
        cancelLightingTasks()
        lightingMessage = nil
        dpiMessage = nil
        buttonsMessage = nil
        info = nil
        battery = nil
        reportedDPI = nil
        wheelColour = nil
        mouseAsleep = false
        lastUpdate = nil
        activeProfile = nil
        lastFingerprintKey = nil
    }

    // MARK: - Lighting / DPI

    func applyLighting(state: DeviceLightingState, persist: Bool = true) async {
        guard let fingerprint = activeProfile?.fingerprint else { return }
        cancelLightingTasks()
        let generation = selectionGeneration
        let lightingRevision = lightingGeneration
        lightingWriteInFlight = true
        defer { if lightingGeneration == lightingRevision { lightingWriteInFlight = false } }

        do {
            try await writeLighting(state, for: fingerprint, persist: persist)
            // Persist as the last-applied state for THIS device.
            guard generation == selectionGeneration,
                  lightingRevision == lightingGeneration else { return }
            if persist {
                presetStore.recordColor(state.color)
                deviceStates.record(lighting: state, for: fingerprint)
            } else {
                deviceStates.previewLighting(state, for: fingerprint)
            }
            if state.frameBrightness == 0 {
                wheelColour = .off
            } else if state.effect == .spectrum || state.effect == .spectrumAlt {
                wheelColour = .multicolour
            } else {
                let scale = Double(state.frameBrightness) / 100
                let c = state.color.clamped()
                wheelColour = WheelColour(RGBColor(red: Int((Double(c.red) * scale).rounded()),
                                                   green: Int((Double(c.green) * scale).rounded()),
                                                   blue: Int((Double(c.blue) * scale).rounded())))
            }
            lightingMessage = persist ? String(localized: "Lighting saved") : String(localized: "Previewing lighting…")
            if persist {
                if usesDirectMode(state) {
                    startKeepalive(color: state.effectiveColor)
                }
            } else {
                // The view can close while this settles. Keep saving owned by
                // the model, and invalidate it on a newer edit or device switch.
                lightingSaveTask = Task { [weak self] in
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    guard !Task.isCancelled, let self,
                          generation == self.selectionGeneration,
                          lightingRevision == self.lightingGeneration else { return }
                    self.lightingSaveTask = nil
                    await self.applyLighting(state: state)
                }
            }
        } catch is CancellationError {
            return
        } catch HIDError.notPermitted {
            guard generation == selectionGeneration,
                  lightingRevision == lightingGeneration else { return }
            await handleAccessDenied()
        } catch {
            guard generation == selectionGeneration,
                  lightingRevision == lightingGeneration else { return }
            lightingMessage = String(localized: "Lighting failed: \(error.localizedDescription)")
            logger.error(.lighting, "applyLighting: \(error.localizedDescription)")
        }
    }

    /// Wait for any current save or indicator restore without starting another operation.
    func waitForPendingLighting() async {
        await lightingSaveTask?.value
        await dpiPreviewRestoreTask?.value
    }

    private func usesDirectMode(_ state: DeviceLightingState) -> Bool {
        state.includeHasteProbe && state.effect == .staticColor
            && activeProfile?.capabilities.contains(.hasteDirect) == true
            && activeProfile?.fingerprint.isPulsefireHasteWireless == false
    }

    private func writeLighting(_ state: DeviceLightingState, for fingerprint: DeviceFingerprint,
                               persist: Bool) async throws {
        let onboard = fingerprint.isPulsefireHasteWireless
        try await deviceService.applyLighting(
            target: state.target, effect: state.effect, color: onboard ? state.color : state.effectiveColor,
            brightness: onboard ? state.frameBrightness : state.brightness, speed: state.speed,
            includeHasteProbe: persist && usesDirectMode(state), persist: persist)
    }

    private func restoreDPIFlashIfNeeded() async throws {
        guard let state = dpiFlashRestoreState, let fingerprint = activeProfile?.fingerprint else { return }
        let revision = lightingGeneration
        dpiPreviewRestoreTask?.cancel()
        dpiPreviewRestoreTask = nil
        try await writeLighting(state, for: fingerprint, persist: false)
        guard revision == lightingGeneration else { return }
        dpiFlashRestoreState = nil
        if usesDirectMode(state) {
            startKeepalive(color: state.effectiveColor)
        }
    }

    func applyPreset(_ preset: LightingPreset) async {
        await applyLighting(state: preset.lightingState)
    }

    /// NGENUITY-style: write every profile (DPI + colour + enable bitmap)
    /// and select the active one in a single batch. Used by the new DPI
    /// pane that mirrors NGENUITY's UX.
    func applyDPIBatch(levels: [DPILevel], activeProfile: Int) async {
        guard let fingerprint = self.activeProfile?.fingerprint else { return }
        let generation = selectionGeneration
        dpiSelectionRevision &+= 1
        let revision = dpiSelectionRevision
        let state = DeviceDPIState(levels: levels, activeProfile: activeProfile)
            .normalized(forHasteWireless: fingerprint.isPulsefireHasteWireless)
        do {
            try await restoreDPIFlashIfNeeded()
            guard generation == selectionGeneration, revision == dpiSelectionRevision else { return }
            try await deviceService.applyDPIBatch(levels: state.levels,
                                                  activeProfile: state.activeProfile)
            guard generation == selectionGeneration, revision == dpiSelectionRevision else { return }
            deviceStates.record(dpi: state, for: fingerprint)
            reportedDPI = state
            dpiMessage = String(localized: "DPI settings saved · active level \(state.activeProfile)")
        } catch HIDError.notPermitted {
            guard generation == selectionGeneration else { return }
            await handleAccessDenied()
        } catch HIDError.deviceNotFound {
            guard generation == selectionGeneration, revision == dpiSelectionRevision else { return }
            dpiMessage = String(localized: "Mouse disconnected. Reconnect the receiver and try again.")
        } catch {
            guard generation == selectionGeneration, revision == dpiSelectionRevision else { return }
            dpiMessage = String(localized: "DPI settings failed: \(error.localizedDescription)")
            logger.error(.hid, "applyDPIBatch: \(error.localizedDescription)")
        }
    }

    // MARK: - Microphones

    func applyMicrophoneMute(_ action: MicrophoneMuteAction, for mic: MicrophoneInfo) async {
        let (accepted, snapshot) = await microphoneIO.applyMute(action, for: mic)
        guard publishMicrophones(snapshot), let accepted, let updated = microphones.first(where: { $0.id == mic.id && $0.uid == mic.uid }) else { return }
        switch action {
        case .system(let muted):
            microphoneMessages[mic.id] = accepted && updated.isMuted == muted
                ? nil : String(localized: "Couldn’t confirm the macOS mute change.")
        case .soloCastHardware(let muted):
            microphoneMessages[mic.id] = accepted && updated.hardwareMuted == muted
                ? nil : String(localized: "Couldn’t confirm the mute change. Check the SoloCast.")
        }
    }

    func observeSoloCastMute(for mic: MicrophoneInfo) async {
        guard mic.isSoloCast, !mic.uid.isEmpty else { return }
        var failures = 0
        while !Task.isCancelled {
            let revision = microphoneReadRevision
            let muted = await microphoneIO.hardwareMute(for: mic.uid)
            guard !Task.isCancelled,
                  let index = microphones.firstIndex(where: { $0.id == mic.id && $0.uid == mic.uid }) else { return }
            if revision == microphoneReadRevision, microphones[index].hardwareMuted != muted {
                microphones[index].hardwareMuted = muted
                microphoneMessages[mic.id] = nil
            }
            failures = muted == nil ? failures + 1 : 0
            guard failures < 4 else { return }
            let delay = failures == 0 ? 1000 : 250 << (failures - 1)
            do { try await Task.sleep(for: .milliseconds(delay)) } catch { return }
        }
    }

    /// Keep at most one worker and the latest slider value per microphone.
    func setMicrophoneVolume(_ percent: Int, for mic: MicrophoneInfo) {
        guard mic.canSetVolume, !mic.uid.isEmpty else { return }
        let uid = mic.uid
        pendingVolumes[uid] = (min(100, max(0, percent)), mic)
        guard volumeTasks[uid] == nil else { return }
        volumeTasks[uid] = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(60)) } catch { return }
                guard let self else { return }
                guard let edit = self.pendingVolumes.removeValue(forKey: uid),
                      self.microphones.contains(where: { $0.uid == uid && $0.id == edit.device.id && $0.canSetVolume })
                else {
                    self.volumeTasks[uid] = nil
                    return
                }
                let (ok, snapshot) = await self.microphoneIO.setVolume(Float(edit.percent) / 100, for: edit.device)
                guard !Task.isCancelled else { return }
                if self.publishMicrophones(snapshot), self.pendingVolumes[uid] == nil,
                   self.microphones.contains(where: { $0.id == edit.device.id && $0.uid == uid }) {
                    self.microphoneMessages[edit.device.id] = ok ? nil
                        : String(localized: "Input volume cannot be changed through CoreAudio")
                }
                if self.pendingVolumes[uid] == nil {
                    self.volumeTasks[uid] = nil
                    return
                }
            }
        }
    }

    func quadCast2SLightingPreference(
        for microphone: MicrophoneInfo
    ) -> QuadCast2SLightingPreference {
        quadCast2SStates.preference(for: microphone)
    }

    func refreshQuadCast2S() async {
        castSnapshotRevision &+= 1
        let revision = castSnapshotRevision
        let snapshot = await quadCast2SService.snapshot()
        guard revision == castSnapshotRevision else { return }
        quadCast2SState = snapshot
        if snapshot.errorMessage != nil || !snapshot.isConnected { quadCast2SControlMessage = nil }
        if snapshot.lightingMode == .autonomous,
           let mic = microphones.first(where: { $0.isQuadCast2S }), canControlLighting(for: mic) {
            var preference = quadCast2SStates.preference(for: mic)
            if preference.mode != .autonomous {
                preference.mode = .autonomous
                quadCast2SStates.record(preference, for: mic)
            }
        }
    }

    func applyQuadCast2SEffect(
        _ source: QuadCast2SEffectConfiguration,
        for microphone: MicrophoneInfo
    ) async {
        let configuration = source.normalized()
        let mode: QuadCast2SLightingMode = configuration.kind == .solid
            ? .staticColor
            : .hostEffect
        let preference = QuadCast2SLightingPreference(
            mode: mode,
            configuration: configuration
        )
        let message = configuration.kind.isAnimated
            ? String(localized: "\(configuration.kind.title) is running")
            : String(localized: "\(configuration.kind.title) applied")
        await changeQuadCastLighting(for: microphone, preference: preference, success: message) {
            try await quadCast2SService.applyLightingEffect(configuration)
        }
    }

    func stopQuadCast2SEffect() async {
        castRevision &+= 1
        let revision = castRevision
        await quadCast2SService.stopLightingEffect()
        guard revision == castRevision else { return }
        quadCast2SControlMessage = String(localized: "Effect paused on its current frame")
        await refreshQuadCast2S()
    }

    func restoreQuadCast2SAutonomousLighting(for microphone: MicrophoneInfo) async {
        var preference = quadCast2SStates.preference(for: microphone)
        preference.mode = .autonomous
        await changeQuadCastLighting(for: microphone, preference: preference,
                                    success: String(localized: "Device animation restored")) {
            try await quadCast2SService.restoreAutonomousLighting()
        }
    }

    private func changeQuadCastLighting(for microphone: MicrophoneInfo,
                                        preference: QuadCast2SLightingPreference, success: String,
                                        operation: () async throws -> Void) async {
        guard canControlLighting(for: microphone) else { return }
        castRevision &+= 1
        let revision = castRevision
        quadCast2SControlMessage = nil
        do {
            try await operation()
            guard revision == castRevision, canControlLighting(for: microphone) else { return }
            quadCast2SStates.record(preference, for: microphone)
            quadCast2SControlMessage = success
            await refreshQuadCast2S()
        } catch is CancellationError {
            return
        } catch {
            guard revision == castRevision else { return }
            await refreshQuadCast2S()
            guard revision == castRevision else { return }
            quadCast2SControlMessage = String(localized: "Lighting failed: \(error.localizedDescription)")
            logger.error(.lighting, "QuadCast 2 S lighting: \(error.localizedDescription)")
        }
    }

    private func canControlLighting(for microphone: MicrophoneInfo) -> Bool {
        let attached = microphones.filter(\.isQuadCast2S)
        guard attached.count <= 1 else {
            quadCast2SControlMessage = QuadCast2SError.ambiguousController.localizedDescription
            return false
        }
        return attached.first?.id == microphone.id && attached.first?.uid == microphone.uid
    }

    // MARK: - Buttons

    /// Send the full set of `0xD4` packets followed by a single commit,
    /// then mirror the new mapping into per-device state so reopening
    /// the editor shows what the device actually has.
    @discardableResult
    func applyButtonAssignments(_ assignments: [ButtonAssignment]) async -> Bool {
        let changes = assignments.filter { PhysicalButton.remappable.contains($0.button) }
        guard let fingerprint = activeProfile?.fingerprint, !changes.isEmpty else { return false }
        let generation = selectionGeneration
        do {
            try await restoreDPIFlashIfNeeded()
            guard generation == selectionGeneration else { return false }
            try await deviceService.applyButtonAssignments(changes)
            guard generation == selectionGeneration else { return false }
            deviceStates.update(fingerprint) { state in
                state.buttons.assignments.removeAll { existing in changes.contains { $0.button == existing.button } }
                state.buttons.assignments.append(contentsOf: changes)
            }
            buttonsMessage = String(localized: "Button assignments applied")
            return true
        } catch HIDError.notPermitted {
            guard generation == selectionGeneration else { return false }
            await handleAccessDenied()
        } catch HIDError.deviceNotFound {
            guard generation == selectionGeneration else { return false }
            buttonsMessage = String(localized: "Mouse disconnected. Reconnect the receiver and try again.")
        } catch {
            guard generation == selectionGeneration else { return false }
            buttonsMessage = String(localized: "Buttons failed: \(error.localizedDescription)")
            logger.error(.hid, "applyButtonAssignments: \(error.localizedDescription)")
        }
        return false
    }

    // MARK: - Device selection

    func setActiveDevice(_ fingerprint: DeviceFingerprint?) async {
        wakeTask?.cancel(); wakeTask = nil
        beginSelection(fingerprint)
        await deviceService.setActiveDevice(fingerprint)
        await refresh()
    }

    private func beginSelection(_ fingerprint: DeviceFingerprint?) {
        selectionGeneration &+= 1
        deniedAccessState = nil
        clearDeviceState()
        lastError = nil
        status = .unknown
        selectedDevice = fingerprint
        selectedHasteID = fingerprint.flatMap { hasteDeviceIDs[$0.attachmentKey] }
        deviceStates.select(fingerprint, hasteID: selectedHasteID)
        history.selectDevice(fingerprint, hasteID: selectedHasteID)
    }

    private static let dpiPreviewDuration: TimeInterval = 1.5

    @discardableResult
    func selectDPIProfile(_ profile: Int, previewColor: RGBColor) async -> Bool {
        guard let fingerprint = activeProfile?.fingerprint else { return false }
        var confirmed = reportedDPI ?? currentDeviceState.dpi
        guard confirmed.isEnabled(profile) else { return false }
        let generation = selectionGeneration
        let lightingRevision = lightingGeneration
        dpiSelectionRevision &+= 1
        let revision = dpiSelectionRevision
        do {
            // The firmware commit also persists the current LED state.
            try await restoreDPIFlashIfNeeded()
            guard generation == selectionGeneration, revision == dpiSelectionRevision else { return false }
            try await deviceService.selectDPIProfile(profile)
        } catch HIDError.notPermitted {
            if generation == selectionGeneration { await handleAccessDenied() }
            return false
        } catch {
            if generation == selectionGeneration, revision == dpiSelectionRevision {
                dpiMessage = String(localized: "Couldn’t select DPI level: \(error.localizedDescription)")
            }
            return false
        }
        guard generation == selectionGeneration, revision == dpiSelectionRevision else { return false }
        confirmed.activeProfile = profile
        deviceStates.record(dpi: confirmed, for: fingerprint)
        reportedDPI = confirmed
        dpiMessage = String(localized: "DPI level \(profile) selected")

        // PF002 already has the indicator colour for this slot. Replacing its
        // frame bank to flash a colour would destroy effects set by another app.
        if fingerprint.isPulsefireHasteWireless { return true }

        // A pending user colour takes precedence over temporary visual feedback.
        guard lightingRevision == lightingGeneration, !lightingWriteInFlight,
              lightingSaveTask == nil else { return true }
        cancelLightingTasks()
        let flashRevision = lightingGeneration
        let state = currentDeviceState.lighting
        dpiFlashRestoreState = state
        do {
            try await deviceService.applyLighting(
                target: state.target, effect: .staticColor, color: previewColor.clamped(),
                brightness: 100, speed: 0, includeHasteProbe: false, persist: false
            )
        } catch HIDError.notPermitted {
            if generation == selectionGeneration { await handleAccessDenied() }
            return true
        } catch {
            logger.warning(.lighting, "DPI indicator failed: \(error.localizedDescription)")
        }

        guard generation == selectionGeneration, revision == dpiSelectionRevision else { return false }
        guard flashRevision == lightingGeneration, dpiFlashRestoreState != nil else { return true }
        dpiPreviewRestoreTask = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: UInt64(Self.dpiPreviewDuration * 1_000_000_000))
                guard let self, self.lightingGeneration == flashRevision else { return }
                self.dpiPreviewRestoreTask = nil
                try await self.restoreDPIFlashIfNeeded()
            } catch is CancellationError {
                return
            } catch HIDError.notPermitted {
                guard let self, self.lightingGeneration == flashRevision else { return }
                await self.handleAccessDenied()
            } catch {
                guard let self, self.lightingGeneration == flashRevision else { return }
                self.lightingMessage = String(localized: "Couldn’t restore lighting: \(error.localizedDescription)")
            }
        }
        return true
    }

    // MARK: - Keepalive

    private func startKeepalive(color: RGBColor) {
        let service = deviceService
        let log = logger
        keepaliveTask?.cancel()
        keepaliveTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    try await service.sendHasteDirectFrame(color)
                } catch HIDError.notPermitted {
                    guard !Task.isCancelled else { return }
                    await self?.handleAccessDenied()
                    return
                } catch {
                    log.warning(.lighting, "keepalive: \(error.localizedDescription)")
                    return
                }
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }
}
