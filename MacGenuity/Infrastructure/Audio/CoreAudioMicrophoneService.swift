//
//  CoreAudioMicrophoneService.swift
//  MacGenuity
//
//  Enumerates HyperX-branded input devices via CoreAudio.
//  CoreAudio types stay confined to this file.
//
//  Push notifications:
//    The service installs CoreAudio property listeners on the system
//    device list AND on each tracked HyperX mic's `Mute` / `Volume`
//    properties. Changes reported by the driver trigger an audio refresh.
//    Supported SoloCast touch sensors are read separately over USB.
//

import CoreAudio
import Foundation

extension Notification.Name {
    /// Fired by `CoreAudioMicrophoneService` when CoreAudio reports a
    /// change on any tracked HyperX mic (device list / mute / volume).
    /// Always delivered on the main queue.
    static let microphoneStateChanged = Notification.Name("MacGenuity.microphoneStateChanged")
}

final class CoreAudioMicrophoneService: AudioService {
    private let logger: LoggerType

    /// One listener block per `(device, address)` so we can remove the
    /// exact pair when the device disconnects. CoreAudio's remove API
    /// requires the same block reference that was passed to add.
    private struct InstalledListener {
        let address: AudioObjectPropertyAddress
        let block: AudioObjectPropertyListenerBlock
    }

    /// `kAudioHardwarePropertyDevices` listener — fires when devices
    /// are plugged / unplugged.
    private var deviceListListener: InstalledListener?
    private var defaultInputListener: InstalledListener?

    /// Per-device listeners (mute + volume). Keyed by AudioObjectID so
    /// we can deregister precisely when that device vanishes.
    private var deviceListeners: [AudioObjectID: [InstalledListener]] = [:]

    init(logger: LoggerType = FileLogger.shared) {
        self.logger = logger
    }

    deinit {
        removeAllListeners()
    }

    func connectedMicrophones() -> [MicrophoneInfo] {
        if deviceListListener == nil { installDeviceListListener() }
        if defaultInputListener == nil { installDefaultInputListener() }
        let devices = allAudioDevices()
        let defaultInput = defaultInputDevice()

        let microphones = devices.compactMap { device -> MicrophoneInfo? in
            let streamCount = inputStreamCount(for: device)
            guard streamCount > 0 else { return nil }

            let name = stringProperty(kAudioObjectPropertyName, for: device) ?? ""
            let manufacturer = stringProperty(kAudioObjectPropertyManufacturer, for: device) ?? ""
            let uid = stringProperty(kAudioDevicePropertyDeviceUID, for: device) ?? ""
            let haystack = "\(name) \(manufacturer) \(uid)".lowercased()

            guard haystack.contains("hyperx")
                || haystack.contains("solocast")
                || haystack.contains("quadcast")
                || haystack.contains("duocast") else { return nil }

            let mute = inputMute(for: device)
            return MicrophoneInfo(
                id: device,
                name: name,
                manufacturer: manufacturer,
                uid: uid,
                sampleRate: doubleProperty(kAudioDevicePropertyNominalSampleRate, for: device),
                inputStreamCount: streamCount,
                volumePercent: volumePercent(for: device),
                isMuted: mute?.muted,
                isDefaultInput: device == defaultInput,
                canSetMute: mute.map { isSettable($0.address, for: device) } ?? false,
                canSetVolume: isInputPropertySettable(kAudioDevicePropertyVolumeScalar, for: device),
                hardwareMuted: soloCastHardwareMute(for: uid)
            )
        }

        refreshDeviceListeners(for: Set(microphones.map(\.id)))
        logger.debug(.audio, "found \(microphones.count) HyperX input device(s)")
        for mic in microphones {
            logger.debug(.audio, "name='\(mic.name)' streams=\(mic.inputStreamCount) sampleRate=\(mic.sampleRate ?? 0) muted=\(mic.isMuted.map(String.init) ?? "?") default=\(mic.isDefaultInput)")
        }
        return microphones
    }

    // MARK: - Property listeners (push updates)

    private func installDefaultInputListener() {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            self?.postChange()
        }
        if AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject),
                                               &address, .main, block) == noErr {
            defaultInputListener = InstalledListener(address: address, block: block)
        }
    }

    /// Watches `kAudioHardwarePropertyDevices` on the system object so
    /// we know when a HyperX mic arrives / leaves. On every change we
    /// reconcile per-device listeners and notify the ViewModel.
    private func installDeviceListListener() {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            self?.postChange()
        }
        let result = AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            DispatchQueue.main,
            block
        )
        if result == noErr {
            deviceListListener = InstalledListener(address: address, block: block)
            logger.info(.audio, "installed device-list property listener")
        } else {
            logger.error(.audio, "failed to install device-list listener result=\(result)")
        }
    }

    /// Diff `trackedDevices` against the currently-attached HyperX mics
    /// and add/remove per-device listeners accordingly.
    private func refreshDeviceListeners(for current: Set<AudioObjectID>) {
        let tracked = Set(deviceListeners.keys)

        for id in tracked.subtracting(current) {
            removeListeners(from: id)
        }
        for id in current.subtracting(tracked) {
            installListeners(on: id)
        }
    }

    /// Listen on mute + volume across both `Main` and legacy-element-1
    /// channels — same pair the read path probes, so we capture changes
    /// no matter which channel CoreAudio exposes for this device.
    private func installListeners(on device: AudioObjectID) {
        let selectors: [AudioObjectPropertySelector] = [
            kAudioDevicePropertyMute,
            kAudioDevicePropertyVolumeScalar
        ]
        let elements: [AudioObjectPropertyElement] = [
            kAudioObjectPropertyElementMain,
            AudioObjectPropertyElement(1)
        ]

        var installed: [InstalledListener] = []
        for selector in selectors {
            for element in elements {
                var address = AudioObjectPropertyAddress(
                    mSelector: selector,
                    mScope: kAudioDevicePropertyScopeInput,
                    mElement: element
                )
                guard AudioObjectHasProperty(device, &address) else { continue }

                let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
                    self?.postChange()
                }
                let result = AudioObjectAddPropertyListenerBlock(
                    device, &address, DispatchQueue.main, block
                )
                if result == noErr {
                    installed.append(InstalledListener(address: address, block: block))
                } else {
                    logger.debug(.audio, "listener add failed device=\(device) sel=\(selector) result=\(result)")
                }
            }
        }
        if !installed.isEmpty {
            deviceListeners[device] = installed
            logger.info(.audio, "installed \(installed.count) listener(s) on device=\(device)")
        }
    }

    private func removeListeners(from device: AudioObjectID) {
        guard let installed = deviceListeners[device] else { return }
        for listener in installed {
            var address = listener.address
            AudioObjectRemovePropertyListenerBlock(
                device, &address, DispatchQueue.main, listener.block
            )
        }
        deviceListeners.removeValue(forKey: device)
    }

    private func removeAllListeners() {
        for device in Array(deviceListeners.keys) {
            removeListeners(from: device)
        }
        if let listener = defaultInputListener {
            var address = listener.address
            AudioObjectRemovePropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject),
                                                    &address, .main, listener.block)
            defaultInputListener = nil
        }
        if let listener = deviceListListener {
            var address = listener.address
            AudioObjectRemovePropertyListenerBlock(
                AudioObjectID(kAudioObjectSystemObject),
                &address,
                DispatchQueue.main,
                listener.block
            )
            deviceListListener = nil
        }
    }

    /// Notifies subscribers on the main queue. Property-listener blocks
    /// already run on `DispatchQueue.main` (we requested that queue when
    /// installing), so no extra hop is required.
    private func postChange() {
        NotificationCenter.default.post(name: .microphoneStateChanged, object: nil)
    }

    // MARK: - Setters

    private func isInputPropertySettable(_ selector: AudioObjectPropertySelector,
                                         for device: AudioObjectID) -> Bool {
        for element in [kAudioObjectPropertyElementMain, 1] {
            var address = AudioObjectPropertyAddress(mSelector: selector,
                mScope: kAudioDevicePropertyScopeInput,
                mElement: AudioObjectPropertyElement(element))
            if AudioObjectHasProperty(device, &address), isSettable(address, for: device) { return true }
        }
        return false
    }

    private func isSettable(_ property: AudioObjectPropertyAddress, for device: AudioObjectID) -> Bool {
        var address = property
        var settable: DarwinBoolean = false
        return AudioObjectIsPropertySettable(device, &address, &settable) == noErr && settable.boolValue
    }

    func soloCastHardwareMute(for uid: String) -> Bool? {
        SoloCastMute.read(for: uid)
    }

    @discardableResult
    func applyMicrophoneMute(_ action: MicrophoneMuteAction, for mic: MicrophoneInfo) -> Bool {
        guard mic.allows(action), !mic.uid.isEmpty,
              stringProperty(kAudioDevicePropertyDeviceUID, for: mic.id) == mic.uid else { return false }
        let written: Bool
        switch action {
        case .soloCastHardware(let muted):
            guard inputMute(for: mic.id)?.muted != true else { return false }
            written = SoloCastMute.setMuted(muted, for: mic.uid)
        case .system(let muted):
            guard var current = inputMute(for: mic.id) else { return false }
            guard current.muted != muted else { return true }
            guard isSettable(current.address, for: mic.id) else { return false }
            var value: UInt32 = muted ? 1 : 0
            written = AudioObjectSetPropertyData(mic.id, &current.address, 0, nil,
                                                 UInt32(MemoryLayout<UInt32>.size), &value) == noErr
        }
        logger.info(.audio, "applyMicrophoneMute(\(action)) device=\(mic.id) ok=\(written)")
        return written
    }

    @discardableResult
    func setMicrophoneVolume(_ scalar: Float, for mic: MicrophoneInfo) -> Bool {
        let deviceID = mic.id
        guard !mic.uid.isEmpty, stringProperty(kAudioDevicePropertyDeviceUID, for: deviceID) == mic.uid else { return false }
        let clamped = max(0, min(1, scalar))
        let written = writeInputScalar(kAudioDevicePropertyVolumeScalar,
                                       value: clamped, for: deviceID)
        logger.info(.audio, "setMicrophoneVolume(\(clamped)) device=\(deviceID) ok=\(written)")
        return written
    }

    private func writeInputScalar(_ selector: AudioObjectPropertySelector,
                                  value: Float,
                                  for device: AudioObjectID) -> Bool
    {
        for element in [kAudioObjectPropertyElementMain, 1] {
            var address = AudioObjectPropertyAddress(
                mSelector: selector,
                mScope: kAudioDevicePropertyScopeInput,
                mElement: AudioObjectPropertyElement(element)
            )
            guard AudioObjectHasProperty(device, &address) else { continue }
            var isSettable: DarwinBoolean = false
            guard AudioObjectIsPropertySettable(device, &address, &isSettable) == noErr,
                  isSettable.boolValue else { continue }
            var local = Float32(value)
            let size = UInt32(MemoryLayout<Float32>.size)
            if AudioObjectSetPropertyData(device, &address, 0, nil, size, &local) == noErr {
                return true
            }
        }
        return false
    }

    // MARK: - Private

    private func allAudioDevices() -> [AudioObjectID] {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        let systemObject = AudioObjectID(kAudioObjectSystemObject)

        guard AudioObjectGetPropertyDataSize(systemObject, &address, 0, nil, &size) == noErr,
              size > 0 else {
            return []
        }

        let count = Int(size) / MemoryLayout<AudioObjectID>.size
        var devices = [AudioObjectID](repeating: 0, count: count)
        var actualSize = size
        let result = devices.withUnsafeMutableBufferPointer { ptr -> OSStatus in
            guard let base = ptr.baseAddress else { return kAudioHardwareUnspecifiedError }
            return AudioObjectGetPropertyData(systemObject, &address, 0, nil, &actualSize, base)
        }
        guard result == noErr else {
            logger.error(.audio, "device enumeration failed result=\(result)")
            return []
        }
        return devices
    }

    private func defaultInputDevice() -> AudioObjectID? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var device = AudioObjectID(0)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        let result = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address, 0, nil, &size, &device
        )
        return result == noErr && device != 0 ? device : nil
    }

    private func inputStreamCount(for device: AudioObjectID) -> Int {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreams,
            mScope: kAudioDevicePropertyScopeInput,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(device, &address, 0, nil, &size) == noErr else {
            return 0
        }
        return Int(size) / MemoryLayout<AudioStreamID>.size
    }

    private func stringProperty(_ selector: AudioObjectPropertySelector,
                                for device: AudioObjectID) -> String?
    {
        var address = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectHasProperty(device, &address) else { return nil }

        var value: CFString?
        var size = UInt32(MemoryLayout<CFString?>.size)
        let result = withUnsafeMutablePointer(to: &value) { pointer -> OSStatus in
            AudioObjectGetPropertyData(device, &address, 0, nil, &size, pointer)
        }
        return result == noErr ? value as String? : nil
    }

    private func doubleProperty(_ selector: AudioObjectPropertySelector,
                                for device: AudioObjectID) -> Double?
    {
        var address = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectHasProperty(device, &address) else { return nil }

        var value = Float64(0)
        var size = UInt32(MemoryLayout<Float64>.size)
        let result = AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value)
        return result == noErr ? Double(value) : nil
    }

    private func volumePercent(for device: AudioObjectID) -> Int? {
        guard let v = scalarInputProperty(kAudioDevicePropertyVolumeScalar, for: device) else {
            return nil
        }
        guard v.isFinite else { return nil }
        return Int((max(0, min(1, v)) * 100).rounded())
    }

    private func scalarInputProperty(_ selector: AudioObjectPropertySelector,
                                     for device: AudioObjectID) -> Float?
    {
        for element in [kAudioObjectPropertyElementMain, 1] {
            var address = AudioObjectPropertyAddress(
                mSelector: selector,
                mScope: kAudioDevicePropertyScopeInput,
                mElement: AudioObjectPropertyElement(element)
            )
            guard AudioObjectHasProperty(device, &address) else { continue }

            var value = Float32(0)
            var size = UInt32(MemoryLayout<Float32>.size)
            if AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr {
                return Float(value)
            }
        }
        return nil
    }

    private func inputMute(for device: AudioObjectID) -> (muted: Bool, address: AudioObjectPropertyAddress)? {
        for element in [kAudioObjectPropertyElementMain, 1] {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyMute,
                mScope: kAudioDevicePropertyScopeInput,
                mElement: AudioObjectPropertyElement(element)
            )
            guard AudioObjectHasProperty(device, &address) else { continue }

            var value = UInt32(0)
            var size = UInt32(MemoryLayout<UInt32>.size)
            if AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr {
                return (value != 0, address)
            }
        }
        return nil
    }
}
