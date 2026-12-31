import AppKit
import ApplicationServices
import Combine

/// Owns the one session tap for the lifetime of the app. No tap or permission
/// request is needed until the user opts into wheel processing.
@MainActor
final class MouseScrolling: ObservableObject {
    static let shared = MouseScrolling()

    enum Issue { case needsAccessibility, unavailable }
    @Published private(set) var issue: Issue?

    private let engine = WheelScrollEngine()
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var observers = Set<AnyCancellable>()
    private var enabled = false

    private init() {}

    func observe(_ settings: AppSettings) {
        settings.$smoothScrolling.combineLatest(settings.$reverseScrolling, settings.$scrollSpeed)
            .sink { [weak self] smooth, reverse, speed in
                guard let self else { return }
                engine.configure(smooth: smooth, reverse: reverse, speed: speed)
                let needsTap = smooth || reverse || speed != 1
                guard needsTap != enabled else { return }
                enabled = needsTap
                refresh()
            }
            .store(in: &observers)
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.willSleepNotification,
                     NSWorkspace.sessionDidResignActiveNotification] {
            workspace.publisher(for: name).receive(on: RunLoop.main)
                .sink { [weak self] _ in self?.engine.cancel() }.store(in: &observers)
        }
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in self?.engine.cancel() }.store(in: &observers)
        NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
            .merge(with: workspace.publisher(for: NSWorkspace.didWakeNotification))
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refresh() }.store(in: &observers)
    }

    func openAccessibility() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        _ = AXIsProcessTrustedWithOptions(options as CFDictionary)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    func refresh() {
        guard enabled else { stop(); issue = nil; return }
        guard AXIsProcessTrusted(), CGPreflightPostEventAccess() else {
            stop()
            issue = .needsAccessibility
            return
        }
        if let tap, CFMachPortIsValid(tap), CGEvent.tapIsEnabled(tap: tap) {
            issue = nil
            return
        }
        stop()
        issue = .unavailable
        let types: [CGEventType] = [.scrollWheel, .flagsChanged, .leftMouseDown, .rightMouseDown,
                                    .otherMouseDown, .mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        guard let tap = CGEvent.tapCreate(tap: .cgAnnotatedSessionEventTap, place: .headInsertEventTap,
            options: .defaultTap, eventsOfInterest: mask, callback: { _, type, event, _ in
                // The run loop source is installed on the main thread only.
                let pass = MainActor.assumeIsolated { MouseScrolling.shared.handle(type, event) }
                return pass ? Unmanaged.passUnretained(event) : nil
            }, userInfo: nil) else { return }
        guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0) else {
            CFMachPortInvalidate(tap)
            return
        }
        self.tap = tap
        self.source = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        guard CGEvent.tapIsEnabled(tap: tap) else { stop(); return }
        issue = nil
    }

    private func stop() {
        engine.cancel()
        if let tap { CFMachPortInvalidate(tap) }
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        source = nil
        tap = nil
    }

    private func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            engine.cancel()
            if enabled, let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return true
        }
        return engine.handle(type, event)
    }
}

// Adapted from SmoothWheel's ScrollEngine (MIT, see SmoothWheel-LICENSE.txt).
// https://github.com/AntonMazur/SmoothWheel/blob/ab36d77a1fffca00598e3e1ad2ebd203f903a9db/Sources/SmoothWheelAppCore/Engine/ScrollEngine.swift
@MainActor
final class WheelScrollEngine {
    private let stream = ScrollEventStream()
    private let clock = ScrollFrameClock()
    private var smooth = false
    private var lastFrame = 0.0
    private var lastTargetTimestamp: Double?
    private var recipient: Int64?
    private let uptime: () -> Double
    private let post: (CGEvent) -> Void

    init(uptime: @escaping () -> Double = { ProcessInfo.processInfo.systemUptime },
         post: @escaping (CGEvent) -> Void = { $0.post(tap: .cgSessionEventTap) }) {
        self.uptime = uptime
        self.post = post
    }

    func configure(smooth: Bool, reverse: Bool, speed: Double = 1) {
        cancel()
        self.smooth = smooth
        stream.reversed = reverse
        stream.speed = AppSettings.validScrollSpeed(speed)
    }

    /// False suppresses a wheel event only when the smoother accepted it.
    func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        guard event.getIntegerValueField(.eventSourceUserData) != ScrollEventStream.marker else { return true }
        let pid = event.getIntegerValueField(.eventTargetUnixProcessID)
        if let recipient, pid > 0, recipient != pid { cancel() }
        switch type {
        case .flagsChanged:
            if ScrollEventStream.meaningfulModifiers(event.flags) != stream.modifiers { cancel() }
            return true
        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            cancel()
            return true
        case .scrollWheel: break
        default: return true
        }
        guard !ScrollEventStream.shouldBypass(event),
              event.getIntegerValueField(.scrollWheelEventScrollPhase) == 0,
              event.getIntegerValueField(.scrollWheelEventMomentumPhase) == 0 else {
            cancel()
            return true
        }
        guard smooth else {
            let scale = stream.reversed ? -stream.speed : stream.speed
            if scale != 1 { Self.scaleWheel(event, by: scale) }
            return true
        }

        let now = uptime()
        let modifiers = ScrollEventStream.meaningfulModifiers(event.flags)
        if modifiers != stream.modifiers { cancel() }
        if !clock.isRunning { stream.advanceIdle(seconds: now - lastFrame) }
        guard stream.acceptEligibleWheel(event, modifiers: modifiers, at: now) else {
            cancel()
            return true
        }
        recipient = pid > 0 ? pid : nil
        if !clock.isRunning { lastFrame = now }
        if !clock.isTracking(event.location) {
            lastTargetTimestamp = nil
            clock.start(at: event.location) { [weak self] in self?.tick() }
        }
        return false
    }

    private static func scaleWheel(_ event: CGEvent, by scale: Double) {
        // Quartz can recalculate related deltas on write. Capture all three
        // representations before changing any of them.
        for (line, point, fixed) in [
            (CGEventField.scrollWheelEventDeltaAxis1, CGEventField.scrollWheelEventPointDeltaAxis1, CGEventField.scrollWheelEventFixedPtDeltaAxis1),
            (.scrollWheelEventDeltaAxis2, .scrollWheelEventPointDeltaAxis2, .scrollWheelEventFixedPtDeltaAxis2)
        ] {
            let lines = event.getDoubleValueField(line)
            let points = event.getDoubleValueField(point)
            let fraction = event.getDoubleValueField(fixed)
            event.setDoubleValueField(line, value: (lines * scale).rounded())
            event.setDoubleValueField(point, value: (points * scale).rounded())
            event.setDoubleValueField(fixed, value: fraction * scale)
        }
    }

    func tick() {
        let now = uptime()
        let elapsed = now - lastFrame
        lastFrame = now
        guard elapsed < 0.5 else { cancel(); return }
        var step = elapsed
        if let previous = lastTargetTimestamp, let target = clock.targetTimestamp {
            let interval = target - previous
            if interval > 0 && interval < 0.5 { step = interval }
        }
        lastTargetTimestamp = clock.targetTimestamp
        if let frame = stream.nextFrame(seconds: step, at: now) { post(frame) }
        if !stream.hasPendingFrames {
            clock.pause()
            recipient = nil
        }
    }

    func cancel() {
        clock.stop()
        stream.reset()
        recipient = nil
        lastTargetTimestamp = nil
    }
}
