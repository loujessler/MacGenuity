// SmoothWheel (MIT), https://github.com/AntonMazur/SmoothWheel/tree/ab36d77a1fffca00598e3e1ad2ebd203f903a9db
// Compiled in the MacGenuity module. See SmoothWheel-LICENSE.txt.
import AppKit
import QuartzCore

/// Main-run-loop clock tied to the display under the wheel event, not our settings window.
/// It runs only while scroll distance is pending. No background mutation or queued frame backlog.
@MainActor public final class ScrollFrameClock {
    public init() {}
    @MainActor private final class Target: NSObject {
        var handler: () -> Void
        init(handler: @escaping () -> Void) { self.handler = handler }
        var timestamp: Double?
        @available(macOS 14.0, *)
        @objc func frame(_ link: CADisplayLink) {
            timestamp = link.targetTimestamp
            handler()
        }
    }
    private var setPaused: ((Bool) -> Void)?
    private(set) var displayLinkStarts = 0
    private(set) var nominalInterval: Double?
    private var invalidate: (() -> Void)?
    private var target: Target?
    private var displayID: CGDirectDisplayID?
    private var displayBounds: CGRect?
    public private(set) var mode = "stopped"
    var targetTimestamp: Double? { target?.timestamp }
    public var isRunning: Bool { mode != "stopped" }

    /// Fast path for subsequent notches: no CoreGraphics or AppKit screen lookup.
    public func isTracking(_ point: CGPoint) -> Bool {
        precondition(Thread.isMainThread)
        return isRunning && (displayBounds?.contains(point) ?? false)
    }

    public func start(at point: CGPoint, handler: @escaping () -> Void) {
        precondition(Thread.isMainThread)
        if isTracking(point) { return }
        if !isRunning, let setPaused, let target, displayBounds?.contains(point) == true {
            target.handler = handler
            mode = "displayLink"
            setPaused(false)
            return
        }
        var display = CGMainDisplayID()
        var count: UInt32 = 0
        if CGGetDisplaysWithPoint(point, 1, &display, &count) != .success || count == 0 { display = CGMainDisplayID() }
        if isRunning, displayID == display { return }
        stop()
        let screen = NSScreen.screens.first { ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == display } ?? NSScreen.main
        let target = Target(handler: handler)
        self.target = target; displayID = display; displayBounds = CGDisplayBounds(display)
        if #available(macOS 14.0, *), let screen {
            let link = screen.displayLink(target: target, selector: #selector(Target.frame(_:)))
            let maximum = Float(max(30, screen.maximumFramesPerSecond))
            link.preferredFrameRateRange = CAFrameRateRange(minimum: min(60, maximum), maximum: maximum, preferred: maximum)
            nominalInterval = 1 / Double(maximum)
            displayLinkStarts += 1
            setPaused = { link.isPaused = $0 }
            link.add(to: .main, forMode: .common)
            invalidate = { link.invalidate() }
            mode = "displayLink"
        } else {
            // macOS 13 compatibility; modern systems use the display link above.
            let rate = Double(max(30, screen?.maximumFramesPerSecond ?? 60))
            nominalInterval = 1 / rate
            let timer = Timer(timeInterval: 1 / rate, repeats: true) { [weak target] _ in
                MainActor.assumeIsolated { target?.handler() }
            }
            timer.tolerance = 0.0005
            RunLoop.main.add(timer, forMode: .common)
            invalidate = { timer.invalidate() }
            mode = "timerFallback"
        }
    }

    /// Keep the display binding across ordinary idle gaps only.
    func pause() {
        precondition(Thread.isMainThread)
        guard let setPaused else { stop(); return }
        setPaused(true)
        target?.timestamp = nil
        target?.handler = {}
        mode = "stopped"
    }

    public func stop() {
        precondition(Thread.isMainThread)
        invalidate?(); invalidate = nil
        setPaused = nil; nominalInterval = nil
        target = nil; displayID = nil; displayBounds = nil; mode = "stopped"
    }
    #if compiler(>=6.2)
    isolated deinit { invalidate?() }
    #else
    deinit { MainActor.assumeIsolated { invalidate?() } }
    #endif
}
