//
//  DeviceProfile.swift
//  MacGenuity
//
//  Public extension point. A `DeviceProfile` describes one HyperX
//  product family: how to identify it, which features it supports,
//  and how to encode/decode its specific HID packets.
//
//  See `Infrastructure/HID/Profiles/PROFILES.md` for a step-by-step
//  guide to authoring a new profile.
//

import Foundation

/// Capabilities a profile can advertise. The UI hides controls for
/// capabilities the active profile does not support.
struct DeviceCapabilities: OptionSet, Hashable {
    let rawValue: Int

    static let info         = DeviceCapabilities(rawValue: 1 << 0)
    static let battery      = DeviceCapabilities(rawValue: 1 << 1)
    static let lighting     = DeviceCapabilities(rawValue: 1 << 2)
    static let dpiProfiles  = DeviceCapabilities(rawValue: 1 << 3)
    static let hasteDirect  = DeviceCapabilities(rawValue: 1 << 4)
    /// `0xD4` — re-bind a physical button to a different mouse / media /
    /// DPI function. NGenuity2 protocol, documented in
    /// hyperx_pulsefire_dart_reverse_engineering.
    static let buttons      = DeviceCapabilities(rawValue: 1 << 5)

    static let all: DeviceCapabilities = [.info, .battery, .lighting, .dpiProfiles, .hasteDirect, .buttons]

    var labels: [String] {
        var out: [String] = []
        if contains(.info)        { out.append("Info") }
        if contains(.battery)     { out.append("Battery") }
        if contains(.lighting)    { out.append("Lighting") }
        if contains(.dpiProfiles) { out.append("DPI") }
        if contains(.buttons)     { out.append("Buttons") }
        if contains(.hasteDirect) { out.append("Haste direct") }
        return out
    }
}

/// A single HID write the profile expects the transport to perform.
struct ProfilePacket {
    enum SendKind { case output, feature }
    enum ReceiveKind { case input, feature, none }

    let bytes: Data
    let reportID: UInt8
    let responsePrefix: [UInt8]?
    /// Where to send this packet. `nil` means "try output, fall back to feature".
    let send: SendKind?
    /// Where to expect a response. `.none` means no reply.
    let receive: ReceiveKind
    /// Whether to also retry with a leading 0x00 report-ID byte if the first try fails.
    let retryWithReportID: Bool
    /// Human-readable label used in logs and the diagnostics view.
    let label: String

    init(bytes: Data,
         send: SendKind? = nil,
         receive: ReceiveKind = .none,
         retryWithReportID: Bool = false,
         reportID: UInt8 = 0,
         responsePrefix: [UInt8]? = nil,
         label: String)
    {
        self.bytes = bytes
        self.reportID = reportID
        self.responsePrefix = responsePrefix
        self.send = send
        self.receive = receive
        self.retryWithReportID = retryWithReportID
        self.label = label
    }
}

/// Lightweight metadata exposed to discovery/UI without leaking IOKit types.
struct DeviceFingerprint: Equatable {
    let vendorID: Int
    let productID: Int
    let product: String
    let usagePage: Int
    let usage: Int
    let maxInput: Int
    let maxOutput: Int
    let maxFeature: Int
    /// Identifies this attachment. Device preferences use the stable key across reconnects.
    var registryEntryID: UInt64?
    var locationID: Int?
    var serialNumber: String?

    var modelInterfaceKey: String {
        String(format: "%04X:%04X:%04X:%04X", vendorID, productID, usagePage, usage)
    }

    var stableKey: String {
        if let serialNumber { return "\(modelInterfaceKey):serial:\(serialNumber)" }
        if let locationID { return "\(modelInterfaceKey):port:\(locationID)" }
        return modelInterfaceKey
    }

    func preferenceKey(hasteID: Data?) -> String {
        guard isPulsefireHasteWireless, let hasteID else { return stableKey }
        return "haste:" + hasteID.base64EncodedString()
    }

    var attachmentKey: String { registryEntryID.map { "registry:\($0)" } ?? stableKey }

    // Vendor-defined interfaces carry device commands rather than standard input events.
    var isVendorControlInterface: Bool { (0xFF00...0xFFFF).contains(usagePage) }

    var isPulsefireHasteWireless: Bool {
        vendorID == 0x03F0 && (productID == 0x028E || productID == 0x048E)
    }

    var isWiredPulsefireHaste: Bool {
        isPulsefireHasteWireless && productID == 0x048E
    }

    func matchesAttachment(_ candidate: DeviceFingerprint) -> Bool {
        if let registryEntryID { return registryEntryID == candidate.registryEntryID }
        return stableKey == candidate.stableKey
    }

    func probeRequests(_ requests: [ProfilePacket]) -> [ProfilePacket] {
        // A receiver with a full interrupt transport can explicitly advertise no feature reports.
        guard maxFeature == 0, maxInput >= PacketUtils.packetSize, maxOutput >= PacketUtils.packetSize else {
            return requests
        }
        let interrupt = requests.filter { $0.send == .output && $0.receive == .input }
        return interrupt.isEmpty ? requests : requests.filter { $0.send != .feature && $0.receive != .feature }
    }

    var lowercaseProduct: String { product.lowercased() }
}

/// Implemented by every supported device family.
///
/// Profiles are registered with `ProfileRegistry`. The registry asks each
/// profile for a `match(...)` confidence score against a discovered device;
/// the highest scorer wins. Return `0.0` to opt out.
protocol DeviceProfile: AnyObject, Sendable {
    /// Stable identifier shown in logs and diagnostics.
    var identifier: String { get }
    /// Friendly name for the UI ("HyperX Pulsefire Haste 2 Wireless").
    var displayName: String { get }
    /// Author / contributor credit.
    var author: String { get }

    var capabilities: DeviceCapabilities { get }

    /// Confidence score in `[0, 1]` for the given device.
    /// Convention: 0.5 = matches by product-name keyword,
    /// 0.8 = matches VID, 0.95 = exact VID+PID, 1.0 = signature certainty.
    func match(_ fingerprint: DeviceFingerprint) -> Double

    // MARK: - Info / battery

    /// Returns the packet sequence required to retrieve hardware info.
    /// The transport will execute these in order until one yields a
    /// response that `parseInfo` accepts.
    func infoRequests() -> [ProfilePacket]
    func parseInfo(_ data: Data) throws -> MouseInfo

    func batteryRequests() -> [ProfilePacket]
    func parseBattery(_ data: Data) throws -> BatteryState

    // MARK: - Lighting / DPI

    func lightingPackets(target: LEDTarget,
                         effect: LEDEffect,
                         color: RGBColor,
                         brightness: Int,
                         speed: Int) -> [ProfilePacket]

    /// Single-profile apply (legacy / live-stream path).
    func dpiPackets(profile: Int, dpi: Int, dpiColor: RGBColor) -> [ProfilePacket]

    /// Full batch apply mirroring NGENUITY's `D3 01 / D3 02×N / D3 03×N /
    /// D3 00` flow. Profiles that override only the legacy `dpiPackets`
    /// will still work via the default implementation below.
    func dpiBatchPackets(levels: [DPILevel], activeProfile: Int) -> [ProfilePacket]

    /// Used by the keep-alive loop. Profiles that don't support direct
    /// per-frame color updates should return `nil`.
    func hasteDirectFrame(_ color: RGBColor) -> ProfilePacket?
    func hasteSetupPacket() -> ProfilePacket?

    // MARK: - Buttons

    /// Build the wire packets for one button re-bind (`0xD4` family).
    /// Profiles without `.buttons` capability return `[]` — the default
    /// implementation does exactly that.
    func buttonAssignmentPackets(_ assignment: ButtonAssignment) -> [ProfilePacket]

    /// Returned packet is sent after a batch of settings writes (DPI,
    /// button remap, etc.) to commit them on the device. NGENUITY uses
    /// `DE 03 00` for this on Pulsefire devices; without it the device
    /// accepts the writes but does not apply them on the next wake.
    /// Profiles that don't need a commit should return `nil`.
    func commitPacket() -> ProfilePacket?
    func commitPacket(for setting: MouseSetting) -> ProfilePacket?
    func selectDPIPacket(_ profile: Int) -> ProfilePacket
}

enum MouseSetting { case lighting, dpi, buttons }

extension DeviceProfile {
    /// Default implementations let new profiles opt into a feature one at a time.
    func hasteDirectFrame(_ color: RGBColor) -> ProfilePacket? { nil }
    func hasteSetupPacket() -> ProfilePacket? { nil }
    func commitPacket() -> ProfilePacket? { nil }
    func commitPacket(for setting: MouseSetting) -> ProfilePacket? { commitPacket() }
    func selectDPIPacket(_ profile: Int) -> ProfilePacket {
        var bytes = PacketUtils.empty(command: 0xD3)
        bytes[3] = 1
        bytes[4] = UInt8(max(1, min(5, profile)))
        return ProfilePacket(bytes: bytes, send: .output, label: "selectDPIProfile")
    }
    func buttonAssignmentPackets(_ assignment: ButtonAssignment) -> [ProfilePacket] { [] }

    /// Default batch implementation: combine per-level `dpiPackets` calls
    /// and a final select. Profiles for devices with different protocols
    /// can override this.
    func dpiBatchPackets(levels: [DPILevel], activeProfile: Int) -> [ProfilePacket] {
        var packets: [ProfilePacket] = []
        for level in levels where level.enabled {
            packets.append(contentsOf:
                dpiPackets(profile: level.index, dpi: level.dpi, dpiColor: level.color)
            )
        }
        return packets
    }
}
