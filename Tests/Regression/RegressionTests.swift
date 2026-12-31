import CoreGraphics
import Foundation

@main
enum RegressionTests {
    @MainActor
    static func main() async throws {
        checkWheelScrolling()
        let polygon = "0x" + String(repeating: "a", count: 40)
        let tron = "T" + String(repeating: "A", count: 33)
        precondition(DonationNetwork.polygon.explorer(for: polygon)?.host == "polygonscan.com")
        precondition(DonationNetwork.tron.explorer(for: tron)?.host == "tronscan.org")
        precondition(DonationNetwork.polygon.explorer(for: tron) == nil)
        precondition(DonationNetwork.tron.explorer(for: tron + "?amount=2") == nil)
        typealias Channel = CoreAudioMicrophoneService.VolumeChannel
        let channel = Channel.select { address in
            Channel(address: address, percent: address.mElement == 0 ? 70 : 20, writable: address.mElement == 1)
        }
        precondition(channel?.address.mElement == 1 && channel?.percent == 20 && channel?.writable == true)
        precondition(Channel.select { _ in nil } == nil)
        let fallback = Channel.select { Channel(address: $0, percent: 70, writable: false) }
        precondition(fallback?.address.mElement == 0 && fallback?.writable == false)
        for rate in [Double.nan, .infinity, -.infinity, -.greatestFiniteMagnitude, .greatestFiniteMagnitude, 0, -1] {
            precondition(MicrophoneInfo.hertz(rate) == nil)
        }
        precondition(MicrophoneInfo.hertz(44100.8) == 44100 && MicrophoneInfo.hertz(nil) == nil)
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let line = FileLogger.redact(home + "/logs 03F0:028E:serial:TestPrivate123")
        precondition(!line.contains(home) && !line.contains("TestPrivate123"))
        let profile: DeviceProfile = PulsefireHasteProfile()
        var editor = DPIEditorState()
        var readback = DeviceDPIState.default
        readback.activeProfile = 3
        editor.receive(readback)
        precondition(editor.draft == readback && !editor.hasChanges)
        editor.draft.levels[4].enabled = true
        editor.draft.activeProfile = 5
        readback.activeProfile = 4
        editor.receive(readback)
        precondition(editor.draft.activeProfile == 5 && editor.hasChanges && !readback.isEnabled(5))
        editor.receive(editor.draft)
        precondition(!editor.hasChanges && editor.draft.isEnabled(5))
        editor.draft.levels[4].dpi = 8000
        editor = DPIEditorState(confirmed: readback)
        precondition(editor.draft == readback && !editor.hasChanges)
        let levels = DeviceDPIState.default.levels
        let packets = profile.dpiBatchPackets(levels: levels, activeProfile: 2)
        precondition(packets.filter { $0.bytes[1] == 1 }.count == 1,
                     "A Haste batch must send exactly one enable bitmap")
        precondition(packets.first?.bytes[4] == 0x0F,
                     "Disabled DPI levels must remain disabled")
        precondition(packets.last?.bytes.prefix(5) == Data([0xD3, 0, 0, 1, 1]),
                     "PF002 selects the second DPI level with wire index one")
        let generic = DefaultHyperXProfile()
        let genericBatch = generic.dpiBatchPackets(levels: levels, activeProfile: 2)
        precondition(genericBatch.count == 10 && genericBatch[0].bytes[4] == 0x0F)
        precondition(genericBatch.last?.bytes.prefix(5) == Data([0xD3, 0, 0, 1, 2]))
        let single = generic.dpiPackets(profile: 2, dpi: 800, dpiColor: PresetColor.yellow.rgb)
        precondition(single.count == 4 && single[0].bytes[4] == 0x1F)
        precondition(single[1].bytes == genericBatch[3].bytes && single[2].bytes == genericBatch[4].bytes)
        precondition(single[3].bytes == genericBatch[9].bytes)
        let fifth = profile.dpiPackets(profile: 5, dpi: 6400, dpiColor: PresetColor.white.rgb)
        precondition(fifth.first { $0.bytes[1] == 2 }?.bytes[2] == 4,
                     "The fifth DPI slot must not overwrite slot four")
        precondition(fifth[0].bytes.prefix(6) == Data([0xD3, 2, 4, 2, 64, 0]))
        try testHasteSideButtons(profile)
        let dpiCommit = profile.commitPacket(for: .dpi)
        precondition(dpiCommit?.bytes.prefix(2) == Data([0xDE, 3]))
        precondition(profile.commitPacket(for: .buttons)?.bytes.prefix(2) == Data([0xDE, 0xFF]))

        // NGENUITY captures from PF002: half-bright red fade and breathing at 50% speed.
        func wheel(_ effect: LEDEffect, _ brightness: Int, _ speed: Int) -> [Data] {
            let commands = profile.lightingPackets(target: .both, effect: effect,
                color: PresetColor.red.rgb, brightness: brightness, speed: speed)
            precondition(commands.allSatisfy { $0.bytes.count == 64 && $0.receive == .input && $0.send == .output })
            return commands.map(\.bytes)
        }
        let fade = wheel(.triggerFade, 50, 50)
        precondition(fade[0].prefix(12) == Data([0xD2, 0, 0x30, 8, 128, 0, 0, 0, 0, 0, 100, 31]))
        let breathing = wheel(.breathing, 100, 50)
        precondition(breathing.map { $0[0] } == [0xD2, 0xDA, 0xDA, 0xDA, 0xDA, 0xDA, 0xDA, 0xD9, 0xDB])
        precondition(breathing[1].prefix(13) == Data([0xDA, 65, 0, 60, 0, 0, 0, 12, 0, 0, 24, 0, 0]))
        precondition(breathing[7].prefix(7) == Data([0xD9, 0, 0, 3, 0x55, 65, 0x23]))
        precondition(wheel(.breathing, 100, 0)[7][5] == 120 && wheel(.breathing, 100, 100)[7][5] == 11)
        let spectrum = wheel(.spectrum, 100, 50)
        precondition(spectrum[1].prefix(10) == Data([0xDA, 100, 0, 60, 255, 0, 0, 255, 12, 0]))
        precondition(spectrum == wheel(.spectrumAlt, 100, 50))
        for effect in LEDEffect.allCases {
            precondition(wheel(effect, 0, 50)[1...6].allSatisfy { $0.dropFirst(4).allSatisfy { $0 == 0 } })
        }
        precondition(profile.commitPacket(for: .lighting)?.bytes.prefix(2) == Data([0xDE, 0xFF]))
        try testWheelReadback(wheel)

        var dpiReport = Data(count: 64)
        dpiReport.replaceSubrange(0..<6, with: [0x53, 0, 0, 0x21, 2, 7])
        dpiReport[12] = 4
        dpiReport[14] = 8
        dpiReport[16] = 24
        let readDPI = try PulsefireHasteProfile.parseDPI(dpiReport)
        precondition(readDPI.activeProfile == 3 && readDPI.levels[2].dpi == 2400)
        dpiReport[4] = 5
        precondition((try? PulsefireHasteProfile.parseDPI(dpiReport)) == nil)
        precondition(HIDTransport.inputCapacity(declared: Int.max) == 4096)
        precondition(HIDTransport.inputCapacity(declared: Int.min) == 65)
        precondition(HIDTransport.inputCapacity(declared: 128) == 129)
        testInputReports()
        let start = DispatchTime.now()
        let budget = HIDReadBudget(start: start)
        let initial = try budget.timeout(now: start)
        let last = try budget.timeout(now: start + .milliseconds(5900))
        precondition(initial == 1500 && last == 100)
        precondition((try? budget.timeout(now: start + .seconds(6))) == nil)
        let cancelled = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            do { _ = try budget.timeout(); return false }
            catch is CancellationError { return true }
            catch { return false }
        }
        let cancelledCleanly = await cancelled.value
        precondition(cancelledCleanly)

        let identifier = Data([2, 2, 1, 2, 3, 4, 1, 0])
        let identifierReport = Data([0x57, 0x13, 0x01, 8]) + identifier + Data(count: 52)
        let parsedIdentifier = try PulsefireHasteProfile.parseIdentifier(identifierReport)
        precondition(parsedIdentifier == identifier)
        precondition(PulsefireHasteProfile.identifierRequest.bytes.prefix(4) == Data([0x57, 0x13, 0x01, 0]))
        for invalid in [Data(identifierReport.prefix(11)), Data([0x57, 0x13, 0x01, 2, 0xEC, 0xAC]) + Data(count: 58)] {
            precondition((try? PulsefireHasteProfile.parseIdentifier(invalid)) == nil)
        }

        var emptyBattery = Data(repeating: 0, count: 64)
        emptyBattery[0] = 0x51
        emptyBattery[3] = 9
        let battery = try profile.parseBattery(emptyBattery)
        precondition(battery.percent == 0 && !battery.isCharging,
                     "An empty battery is a valid battery state")
        for length in 0..<6 {
            do {
                _ = try profile.parseBattery(Data(emptyBattery.prefix(length)))
                preconditionFailure("Truncated battery reports must fail")
            } catch is HIDError {}
        }

        let unrelated = DeviceFingerprint(vendorID: 0x03F0, productID: 1,
            product: "HP Keyboard", usagePage: 1, usage: 6,
            maxInput: 64, maxOutput: 64, maxFeature: 64)
        precondition(DefaultHyperXProfile().match(unrelated) == 0,
                     "An HP vendor ID alone must never authorize mouse commands")
        let soloCast = DeviceFingerprint(vendorID: 0x03F0, productID: 1,
            product: "HyperX SoloCast", usagePage: 0xFF00, usage: 1,
            maxInput: 64, maxOutput: 64, maxFeature: 64)
        precondition(DefaultHyperXProfile().match(soloCast) == 0)
        precondition(profile.match(soloCast) == 0)
        precondition(QuadCastProfile().match(soloCast) > 0)
        let haste = DeviceFingerprint(vendorID: 0x03F0, productID: 0x028E,
            product: "HyperX Pulsefire Haste Wireless", usagePage: 0xFF00, usage: 1,
            maxInput: 64, maxOutput: 64, maxFeature: 64, registryEntryID: 1)
        precondition(profile.match(haste) > DefaultHyperXProfile().match(haste),
                     "The specific Haste profile must win over the generic driver")
        try testRecovery(haste)
        let registry = ProfileRegistry.shared
        precondition(registry.supportsMouseControls(haste))
        precondition(!registry.supportsMouseControls(soloCast) && !registry.supportsMouseControls(unrelated))
        let secondInterface = DeviceFingerprint(vendorID: haste.vendorID, productID: haste.productID,
            product: haste.product, usagePage: 0xFF13, usage: 1,
            maxInput: 64, maxOutput: 64, maxFeature: 64)
        let keyboardInterface = DeviceFingerprint(vendorID: haste.vendorID, productID: haste.productID,
            product: haste.product, usagePage: 1, usage: 6, maxInput: 8, maxOutput: 0, maxFeature: 0)
        precondition(registry.preferredInterface(in: [haste, keyboardInterface]) == haste)
        let interfaces = [secondInterface, keyboardInterface, haste]
        precondition(registry.preferredInterface(in: interfaces) == registry.preferredInterface(in: interfaces.reversed()),
                     "Discovery order must not change the representative interface")
        var firstReceiver = haste
        firstReceiver.locationID = 100
        var secondReceiver = haste
        secondReceiver.locationID = 200
        secondReceiver.registryEntryID = 2
        var inputInterface = keyboardInterface
        inputInterface.locationID = firstReceiver.locationID
        let receivers = [inputInterface, secondReceiver, firstReceiver]
        precondition(registry.representativeDevices(in: receivers) == [firstReceiver, secondReceiver])
        precondition(!firstReceiver.matchesAttachment(secondReceiver))
        precondition(ConfigurableDevice.hid(unrelated).category == .other)
        precondition(ConfigurableDevice.hid(firstReceiver).id != ConfigurableDevice.hid(secondReceiver).id)
        let interruptOnly = DeviceFingerprint(vendorID: haste.vendorID, productID: haste.productID,
            product: haste.product, usagePage: 0xFF00, usage: 1, maxInput: 64, maxOutput: 64, maxFeature: 0)
        precondition(interruptOnly.probeRequests(profile.batteryRequests()).map(\.send) == [.output])
        precondition(profile.match(keyboardInterface) == 0 && !registry.supportsMouseControls(keyboardInterface))
        precondition(haste.probeRequests(DefaultHyperXProfile().batteryRequests()).map(\.send) == [.output, .feature])
        let haste2 = DeviceFingerprint(vendorID: 0x03F0, productID: 0x0F98, product: "HyperX Pulsefire Haste 2 Wireless",
            usagePage: 0xFF00, usage: 1, maxInput: 64, maxOutput: 64, maxFeature: 0)
        let batteryProfile = registry.resolve(for: haste2)!
        precondition(batteryProfile.capabilities == [.battery] && registry.supportsMouseControls(haste2))
        let query = batteryProfile.batteryRequests()[0]
        precondition(query.reportID == 0x50 && query.responsePrefix == [0x51, 2] && query.bytes.prefix(2) == Data([0x50, 2]))
        let charged = try batteryProfile.parseBattery(Data([0x51, 2, 99, 1]))
        precondition(charged.percent == 99 && charged.isCharging)
        for invalid in [[0xFF, 0x51, 2, 9], [0x51, 3, 9, 0], [0x51, 2, 101, 0], [0x51, 2]] as [[UInt8]] {
            precondition((try? batteryProfile.parseBattery(Data(invalid))) == nil)
        }
        let disabled = levels.map { DPILevel(index: $0.index, dpi: $0.dpi,
                                             color: $0.color, enabled: false) }
        let safe = DeviceDPIState(levels: disabled, activeProfile: 5).normalized()
        precondition(safe.levels[4].enabled && safe.activeProfile == 5)
        let corrupt = DeviceDPIState(levels: [DPILevel(index: 2, dpi: Int.max,
            color: RGBColor(red: -1, green: 300, blue: 0), enabled: true)], activeProfile: 99).normalized()
        precondition(corrupt.levels.count == 5 && corrupt.levels[1].dpi == 16_000)
        precondition(corrupt.levels[1].color == RGBColor(red: 0, green: 255, blue: 0))
        precondition(Data.parseHex("+1") == nil)
        precondition(Data.parseHex("0xDE, AD BE EF") == Data([0xDE, 0xAD, 0xBE, 0xEF]))
        precondition(Data.parseHex("deadBEEF") == Data([0xDE, 0xAD, 0xBE, 0xEF]))
        for invalid in ["D0xE", "D E", "DE 0x", "0x+1"] {
            precondition(Data.parseHex(invalid) == nil)
        }
        precondition(RGBColor.parseHex("#aBc")?.hexString == "AABBCC")
        precondition(RGBColor.parseHex(" 12aBcD ")?.hexString == "12ABCD")
        for invalid in ["12GG34", "0x1234", "+12345", "#12", "１２３"] {
            precondition(RGBColor.parseHex(invalid) == nil, "Reject the entire invalid colour")
        }
        print("Mouse protocol and profile regression tests passed")
        try await ViewModelTests.run(fingerprint: haste, soloCast: soloCast, unrelated: unrelated)
    }

    private static func testHasteSideButtons(_ profile: DeviceProfile) throws {
        let previous = Data(#"""
        {"assignments":[{"button":4,"action":{"macNavigation":{"_0":47}}},
                        {"button":3,"action":{"macNavigation":{"_0":48}}},
                        {"button":2,"action":{"media":{"_0":4}}}]}
        """#.utf8)
        let saved = try JSONDecoder().decode(DeviceButtonState.self, from: previous)
        precondition(saved.action(for: .sideBack) == .macNavigation(.back))
        precondition(saved.action(for: .sideForward) == .macNavigation(.forward))
        precondition(saved.action(for: .middle) == .media(.mute))
        for entry in saved.assignments where entry.button != .middle {
            precondition(profile.buttonAssignmentPackets(entry).isEmpty,
                         "A saved navigation macro must never be sent to the mouse")
            precondition(DefaultHyperXProfile().buttonAssignmentPackets(entry).isEmpty)
        }

        let cases: [(PhysicalButton, ButtonAction, UInt8, UInt8)] = [
            (.sideBack, .factoryDefault(for: .sideBack), 3, 4),
            (.sideForward, .factoryDefault(for: .sideForward), 4, 5),
            (.sideBack, .mouseButton(.forward), 3, 5),
            (.sideForward, .mouseButton(.back), 4, 4)
        ]
        for (button, action, slot, code) in cases {
            let packets = profile.buttonAssignmentPackets(.init(button: button, action: action))
            precondition(packets.count == 1)
            let packet = packets[0]
            precondition(packet.bytes == Data([0xD4, slot, 1, 2, code, 0]) + Data(count: 58))
            precondition(packet.send == .output && packet.receive == .input)
            precondition(packet.responsePrefix == [0xD4, slot, 1, 2, 0xEC, 0xAC])
        }
    }

    private static func testWheelReadback(_ wheel: (LEDEffect, Int, Int) -> [Data]) throws {
        func read(_ effect: LEDEffect, _ brightness: Int) throws -> WheelColour {
            let bank = wheel(effect, brightness, 50)
            return try PulsefireHasteProfile.readWheelColour { request in
                switch request.bytes[0] {
                case 0x52:
                    if effect == .triggerFade { return Data([0x52, 0, 0, 10, 3, 0, 31, 100, 128, 0, 0, 0, 0, 0]) }
                    return Data([0x52, 0, 0, 10, 4, 0, 0, 100, 255, 255, 255, 0, 0, 0])
                case 0x59:
                    return Data([0x59]) + bank[7].dropFirst()
                case 0x5A:
                    return Data([0x5A]) + bank[Int(request.bytes[2]) + 1].dropFirst()
                default: throw HIDError.unexpectedResponse
                }
            }
        }
        let solid = try read(.staticColor, 50)
        let fade = try read(.triggerFade, 50)
        let breathe = try read(.breathing, 100)
        let spectrum = try read(.spectrum, 50)
        let off = try read(.spectrum, 0)
        precondition(solid == .single(RGBColor(red: 128, green: 0, blue: 0)) && fade == solid)
        precondition(breathe == .single(PresetColor.red.rgb) && spectrum == .multicolour && off == .off)
        precondition((try? PulsefireHasteProfile.readWheelColour { _ in Data([0x52]) }) == nil)
    }

    private static func testInputReports() {
        let capture = InputReportCapture(capacity: 65)
        func report(_ bytes: [UInt8], id: UInt32 = 0) {
            bytes.withUnsafeBufferPointer { capture.handle($0.baseAddress!, length: $0.count, reportID: id) }
        }
        let ack: [UInt8] = [0xDA, 65, 2, 2, 0xEC, 0xAC]
        capture.beginWaiting(for: 0xDA, prefix: ack)
        report([0xDA, 65, 1, 2, 0xEC, 0xAC])
        precondition(capture.waitForMatch(until: Date()) == nil)
        report(ack)
        precondition(capture.waitForMatch(until: Date()) == Data(ack))
        capture.endWaiting()
        for bytes: [UInt8] in [[2, 41, 0], [0x51, 2, 41, 0]] {
            capture.beginWaiting(for: 0x50, prefix: [0x51, 2])
            report(bytes, id: 0x52)
            precondition(capture.waitForMatch(until: Date()) == nil)
            report(bytes, id: 0x51)
            precondition(capture.waitForMatch(until: Date()) == Data([0x51, 2, 41, 0]))
            capture.endWaiting()
        }
    }
}

private extension RegressionTests {
    @MainActor static func checkWheelScrolling() {
        func wheel(_ y: Int32 = 3, _ x: Int32 = 0) -> CGEvent {
            let event = CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 2,
                                wheel1: y, wheel2: x, wheel3: 0)!
            event.flags = []
            return event
        }
        var now = 1.0
        var output: [CGEvent] = []
        let engine = WheelScrollEngine(uptime: { now }, post: { output.append($0) })
        func advance(_ count: Int) {
            for _ in 0..<count {
                now += 1.0 / 120
                engine.tick()
            }
        }

        let native = wheel(3, -2)
        let fields: [CGEventField] = [.scrollWheelEventDeltaAxis1, .scrollWheelEventPointDeltaAxis1,
            .scrollWheelEventFixedPtDeltaAxis1, .scrollWheelEventDeltaAxis2, .scrollWheelEventPointDeltaAxis2,
            .scrollWheelEventFixedPtDeltaAxis2]
        let original = fields.map { native.getDoubleValueField($0) }
        precondition(engine.handle(.scrollWheel, native))
        precondition(fields.map { native.getDoubleValueField($0) } == original)
        engine.configure(smooth: false, reverse: true)
        precondition(engine.handle(.scrollWheel, native))
        precondition(fields.map { native.getDoubleValueField($0) } == original.map { -$0 })
        precondition(native.getIntegerValueField(.scrollWheelEventIsContinuous) == 0 && output.isEmpty)

        for speed in [0.5, 1.5, 3.0, Double.nan, .infinity, -1.0] {
            let multiplier = (0.5...3).contains(speed) ? speed : 1
            for smooth in [false, true] {
                for reverse in [false, true] {
                    let scale = multiplier * (reverse ? -1 : 1)
                    engine.configure(smooth: smooth, reverse: reverse, speed: speed)
                    let input = wheel(4, -2)
                    let values = fields.map { input.getDoubleValueField($0) }
                    precondition(engine.handle(.scrollWheel, input) == !smooth)
                    if smooth {
                        advance(150)
                        for k in [1, 4] {
                            let total = output.reduce(0.0) { $0 + $1.getDoubleValueField(fields[k]) }
                            precondition(total == values[k] * scale, "Smoothing must preserve scaled travel on each axis")
                        }
                        output.removeAll()
                    } else {
                        precondition(fields.map { input.getDoubleValueField($0) } == values.map { $0 * scale })
                        precondition(output.isEmpty)
                    }
                }
            }
        }

        for reversed in [false, true] {
            engine.configure(smooth: true, reverse: reversed)
            let event = wheel()
            let distance = event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1)
            precondition(!engine.handle(.scrollWheel, event))
            advance(100)
            let deltas = output.map { $0.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) }
            precondition(deltas.count > 1 && deltas.reduce(0, +) == (reversed ? -distance : distance))
            precondition(output.allSatisfy { $0.getIntegerValueField(.scrollWheelEventIsContinuous) == 1 })
            precondition(engine.handle(.scrollWheel, output[0]), "Synthetic frames must pass through")
            output.removeAll()
        }
        for smooth in [false, true] {
            engine.configure(smooth: smooth, reverse: true, speed: 2)
            for field in [CGEventField.scrollWheelEventIsContinuous, .scrollWheelEventScrollPhase, .scrollWheelEventMomentumPhase] {
                let event = wheel()
                event.setIntegerValueField(field, value: 1)
                precondition(engine.handle(.scrollWheel, event) && event.getIntegerValueField(.scrollWheelEventDeltaAxis1) == 3)
            }
            for flag in [CGEventFlags.maskControl, .maskCommand, .maskAlternate] {
                let event = wheel()
                event.flags = flag
                precondition(engine.handle(.scrollWheel, event) && event.getIntegerValueField(.scrollWheelEventDeltaAxis1) == 3)
            }
        }
        engine.configure(smooth: true, reverse: false)
        precondition(!engine.handle(.scrollWheel, wheel()))
        advance(3)
        output.removeAll()
        precondition(!engine.handle(.scrollWheel, wheel(-3)))
        advance(5)
        precondition(!output.isEmpty && output.allSatisfy { $0.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) < 0 })
        engine.configure(smooth: false, reverse: false)
        output.removeAll()
        advance(60)
        precondition(output.isEmpty, "Disabling scrolling must cancel the glide")
        print("Mouse wheel smoothing, reversal, cancellation and trackpad bypass tests passed")
    }
}
