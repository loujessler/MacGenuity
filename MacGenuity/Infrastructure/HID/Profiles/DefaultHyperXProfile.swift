//
//  DefaultHyperXProfile.swift
//  MacGenuity
//
//  Generic NGenuity2-style profile that works with most HyperX wireless
//  mice (Pulsefire family). Used as the fallback when no more specific
//  profile claims a device.
//

import Foundation

final class DefaultHyperXProfile: DeviceProfile {
    let identifier = "hyperx.default"
    let displayName = "Generic HyperX (NGenuity2)"
    let author = "MacGenuity"

    let capabilities: DeviceCapabilities = [.info, .battery, .lighting, .dpiProfiles, .hasteDirect, .buttons]

    static func recognizesMouse(_ fp: DeviceFingerprint) -> Bool {
        let lower = fp.lowercaseProduct
        // HP and Kingston vendor IDs also identify unrelated keyboards and
        // storage devices; they are not evidence of this mouse protocol.
        guard lower.contains("pulsefire"), !fp.isPulsefireHasteWireless,
              !(fp.vendorID == 0x03F0 && fp.productID == 0x0F98),
              !lower.contains("haste 2"), !lower.contains("haste2"),
              !lower.contains("pulsefire mat"), !lower.contains("mouse pad") else { return false }

        // Hard opt-out for non-mouse families. The HyperX VIDs are shared
        // across mice, headsets and microphones; a SoloCast on VID 0x03F0
        // would otherwise score 0.6 here, get picked as the "best" HID
        // candidate, and then explode trying to speak the Pulsefire mouse
        // protocol to a mic — surfaced as a misleading "device not found"
        // error with no obvious recovery.
        let nonMouseKeywords = ["cast", "cloud", "headset", "alloy"]
        if nonMouseKeywords.contains(where: { lower.contains($0) }) {
            return false
        }

        return true
    }

    func match(_ fp: DeviceFingerprint) -> Double {
        let size = PacketUtils.packetSize
        guard Self.recognizesMouse(fp),
              fp.maxFeature >= size || (fp.maxOutput >= size && fp.maxInput >= size) else { return 0 }
        let known: Set<Int> = [0x0951, 0x03F0]
        let lower = fp.lowercaseProduct
        var score = 0.0
        if known.contains(fp.vendorID) { score += 0.6 }
        if lower.contains("hyperx")    { score += 0.15 }
        if lower.contains("pulsefire") { score += 0.15 }

        // Prefer the vendor-specific HID interface (control surface).
        if fp.usagePage == 0xFF13 || fp.usagePage == 0xFF00 { score += 0.1 }
        if fp.maxFeature >= PacketUtils.packetSize { score += 0.05 }
        if fp.maxOutput  >= PacketUtils.packetSize { score += 0.05 }

        return min(score, 0.95)
    }

    // MARK: - Info / battery

    func infoRequests() -> [ProfilePacket] {
        let packet = PacketUtils.empty(command: 0x50)
        return [
            ProfilePacket(bytes: packet, send: .output, receive: .input, label: "info via output→input"),
            ProfilePacket(bytes: packet, send: .feature, receive: .feature,
                          retryWithReportID: true, label: "info via feature")
        ]
    }

    func parseInfo(_ data: Data) throws -> MouseInfo {
        let off = try PacketUtils.validate(data, command: 0x50, minPayloadLength: 0x21)
        let base = data.startIndex
        let pid = Int(data[base + off + 4]) | (Int(data[base + off + 5]) << 8)
        let vid = Int(data[base + off + 6]) | (Int(data[base + off + 7]) << 8)
        guard pid != 0 || vid != 0 else {
            throw HIDError.malformedReport(reason: String(localized: "info report has zero VID/PID"))
        }
        let fw = "\(data[base + off + 0x0B]).\(data[base + off + 0x0A]).\(data[base + off + 9]).\(data[base + off + 8])"

        let scanStart = base + off
        let scanEnd = min(data.endIndex, scanStart + 64)
        let scanRegion = data[scanStart..<scanEnd]
        let nameStart = scanRegion.firstRange(of: Data("HyperX".utf8))?.lowerBound ?? (base + off + 0x0C)
        let nameEnd = min(data.endIndex, nameStart + 40)
        let nameRegion = data[nameStart..<nameEnd]
        let printable = nameRegion.map { byte -> Character in
            (0x20...0x7E).contains(byte) ? Character(UnicodeScalar(byte)) : " "
        }
        let name = String(printable)
            .trimmingCharacters(in: .whitespaces)
            .components(separatedBy: .whitespaces)
            .filter { !$0.isEmpty }
            .joined(separator: " ")

        return MouseInfo(name: name, firmware: fw, vendorID: vid, productID: pid)
    }

    func batteryRequests() -> [ProfilePacket] {
        let packet = PacketUtils.empty(command: 0x51)
        return [
            ProfilePacket(bytes: packet, send: .output, receive: .input, label: "battery via output→input"),
            ProfilePacket(bytes: packet, send: .feature, receive: .feature,
                          retryWithReportID: true, label: "battery via feature")
        ]
    }

    func parseBattery(_ data: Data) throws -> BatteryState {
        let off = try PacketUtils.validate(data, command: 0x51, minPayloadLength: 6,
                                           allowEmptyPayload: true)
        let base = data.startIndex
        let percent = Int(data[base + off + 4])
        guard (0...100).contains(percent) else {
            throw HIDError.malformedReport(reason: String(localized: "battery percent out of range (\(percent))"))
        }
        return BatteryState(percent: percent, isCharging: data[base + off + 5] != 0)
    }

    // MARK: - Lighting

    func lightingPackets(target: LEDTarget,
                         effect: LEDEffect,
                         color: RGBColor,
                         brightness: Int,
                         speed: Int) -> [ProfilePacket]
    {
        let safeColor = color.clamped()
        let safeBrightness = UInt8(min(100, max(0, brightness)))
        let safeSpeed = UInt8(min(100, max(0, speed)))

        var packet = Data(count: PacketUtils.packetSize)
        packet[0] = 0xD2
        packet[1] = UInt8(target.rawValue)
        packet[2] = UInt8(effect.rawValue)
        packet[3] = 0x08
        packet[4] = UInt8(safeColor.red)
        packet[5] = UInt8(safeColor.green)
        packet[6] = UInt8(safeColor.blue)
        packet[7] = UInt8(safeColor.red)
        packet[8] = UInt8(safeColor.green)
        packet[9] = UInt8(safeColor.blue)
        packet[10] = safeBrightness
        packet[11] = safeSpeed
        return [ProfilePacket(bytes: packet, label: "setLED")]
    }

    func dpiPackets(profile: Int, dpi: Int, dpiColor: RGBColor) -> [ProfilePacket] {
        // Preserve the legacy single-level command's enable-all bitmap.
        let level = DPILevel(index: max(1, min(5, profile)), dpi: dpi, color: dpiColor, enabled: true)
        return [enablePacket(bits: 0x1F)] + levelPackets(level) + [selectDPIPacket(level.index)]
    }

    private func enablePacket(bits: UInt8) -> ProfilePacket {
        var bytes = PacketUtils.empty(command: 0xD3)
        bytes[1] = 1
        bytes[3] = 1
        bytes[4] = bits
        return ProfilePacket(bytes: bytes, label: "enableDPIProfiles bits=0x\(String(format: "%02X", bits))")
    }

    /// The value and colour use a zero-based index. Selection is one-based.
    private func levelPackets(_ level: DPILevel) -> [ProfilePacket] {
        let index = UInt8(level.index - 1)
        let dpi = DeviceDPIState.clampDPI(level.dpi, forHasteWireless: false)
        let steps = dpi / 50
        let rgb = level.color.clamped()
        var value = PacketUtils.empty(command: 0xD3)
        value.replaceSubrange(1...5, with: [2, index, 2, UInt8(steps & 0xFF), UInt8(steps >> 8)])
        var color = PacketUtils.empty(command: 0xD3)
        color.replaceSubrange(1...6, with: [3, index, 3, UInt8(rgb.red), UInt8(rgb.green), UInt8(rgb.blue)])
        return [
            ProfilePacket(bytes: value, label: "setDPIValue p=\(level.index) dpi=\(dpi)"),
            ProfilePacket(bytes: color, label: "setDPIChangeColor p=\(level.index)")
        ]
    }

    // MARK: - Haste direct

    func hasteSetupPacket() -> ProfilePacket? {
        var packet = Data(count: PacketUtils.packetSize)
        packet[0] = 0x04
        packet[1] = 0xF2
        packet[7] = 0x02
        return ProfilePacket(bytes: packet, send: .output, receive: .none, label: "hasteDirectSetup")
    }

    func hasteDirectFrame(_ color: RGBColor) -> ProfilePacket? {
        let safe = color.clamped()
        var packet = Data(count: PacketUtils.packetSize)
        packet[0] = 0x81
        packet[1] = UInt8(safe.red)
        packet[2] = UInt8(safe.green)
        packet[3] = UInt8(safe.blue)
        packet[7] = 0x02
        return ProfilePacket(bytes: packet, send: .output, receive: .none, label: "hasteDirectColor")
    }

    /// Full DPI batch matching NGENUITY's wire-captured order:
    ///   1. `D3 01 00 01 BITS` — enable bitmap (which profiles cycle)
    ///   2. `D3 02 P 02 LO HI` — DPI value for each enabled level (P 0-based)
    ///   3. `D3 03 P 03 R G B` — indicator colour for each enabled level
    ///   4. `D3 00 00 01 N`     — select active (N 1-based)
    /// Caller wraps with `commitPacket()` (`DE 03 00`).
    func dpiBatchPackets(levels: [DPILevel], activeProfile: Int) -> [ProfilePacket] {
        let state = DeviceDPIState(levels: levels, activeProfile: activeProfile).normalized()
        // Enable bitmap: bit `(profile - 1)` set means that profile is
        // included in the on-mouse cycle. NGENUITY's pcap only ever
        // showed `0x1F` (all five enabled), so the per-bit mapping had
        // to be inferred — verified empirically: disabling profile 5
        // produced `0x0F`, profile 1 → bit 0, profile 5 → bit 4.
        let enabled = state.levels.filter(\.enabled)
        let bits = enabled.reduce(UInt8.zero) { $0 | (1 << ($1.index - 1)) }
        return [enablePacket(bits: bits)] + enabled.flatMap(levelPackets) + [selectDPIPacket(state.activeProfile)]
    }

    // MARK: - Button assignments (0xD4 — NGenuity2 protocol)

    /// `D4 PB AT 02 CODE 04` — see santeri3700/hyperx_pulsefire_dart_reverse_engineering
    /// /protocol/index.md#set-button-assignment.
    ///
    ///   • byte 1 = physical button (0x00…0x05)
    ///   • byte 2 = assignment type (0x01 mouse, 0x03 media, 0x07 DPI switch)
    ///   • byte 3 = `0x02` — "2 bytes follow"
    ///   • byte 4 = function code
    ///   • byte 5 = `0x04` for everything except macros (0x00). We don't
    ///     emit macros from here, so this is hardcoded.
    ///
    /// The packet must be followed by `commitPacket()` (`DE 03 00`) for
    /// the device to apply it on the next event — same as DPI batches.
    func buttonAssignmentPackets(_ assignment: ButtonAssignment) -> [ProfilePacket] {
        guard let binding = assignment.action.simpleBinding else { return [] }
        var packet = Data(count: PacketUtils.packetSize)
        packet[0] = 0xD4
        packet[1] = UInt8(assignment.button.rawValue)
        packet[2] = binding.type
        packet[3] = 0x02
        packet[4] = binding.code
        packet[5] = 0x04
        return [
            ProfilePacket(bytes: packet,
                          label: "setButton \(assignment.button.title) → \(assignment.action.title)")
        ]
    }

    /// `DE 03 00` — NGENUITY sends this immediately after every DPI / button
    /// settings batch on Pulsefire devices. Without it, individual setting
    /// writes are accepted but do not actually take effect.
    func commitPacket() -> ProfilePacket? {
        var packet = Data(count: PacketUtils.packetSize)
        packet[0] = 0xDE
        packet[1] = 0x03
        return ProfilePacket(bytes: packet, send: .output, receive: .none, label: "commitSettings")
    }
}
