// SmoothWheel (MIT), https://github.com/AntonMazur/SmoothWheel/tree/ab36d77a1fffca00598e3e1ad2ebd203f903a9db
// Compiled in the MacGenuity module. See SmoothWheel-LICENSE.txt.
import Foundation

/// Conserves wheel distance, cancels old momentum on reversal, and uses elapsed time.
public struct ScrollSmoother {
    public private(set) var remaining = 0.0
    private(set) var velocity = 0.0
    static let burstGap = 0.18
    // A finished step can still be part of a steady sequence of wheel inputs.
    private var lastShortInput: Double?
    private static let shortRamp = 0.060
    // Leave room for the last 60 Hz refresh within the 120 ms landing budget.
    private static let shortDurationLimit = 0.100
    private static let shortDistance = 6.0
    private static let pacingRate = 120.0
    private var inputAge = 0.0
    private var lastDirection: FloatingPointSign?
    // Input budget less integer points emitted, including fractional credit.
    private var owed = 0.0
    var distanceError: Double { abs(owed) }
    private var deferredTime = 0.0
    private var impulseSize = 0.0
    private var coastTime = 0.0
    private var awaitingFirstPoint = true
    private var segment: Segment?

    private struct Segment {
        enum Curve { case shortInput, paced, braking }
        let curve: Curve
        let distance: Double
        let speed: Double
        let duration: Double
        var elapsed = 0.0
    }

    public init() {}

    public mutating func reset() { self = ScrollSmoother() }

    public mutating func add(_ distance: Double) { add(distance, at: nil) }

    mutating func add(_ distance: Double, at time: Double?) {
        guard distance.isFinite, distance != 0 else { return }
        if let lastDirection, lastDirection != distance.sign { reset() }
        lastDirection = distance.sign
        inputAge = 0
        let starting = remaining == 0
        let next = remaining + distance
        let capped = min(2400, max(-2400, next))
        owed += capped == next ? distance : capped - remaining
        remaining = capped
        coastTime = 0
        segment = nil
        impulseSize = abs(remaining)
        if let duration = pacingDuration(for: abs(distance), at: time) {
            velocity = remaining / duration
            segment = Segment(curve: .paced, distance: remaining, speed: velocity, duration: duration)
        } else if starting {
            // Match the 3-point ramp's 50 pt/s onset until the regular
            // initial velocity catches up. Refills keep their current speed.
            let speed = max(50, impulseSize * 4)
            velocity = remaining.sign == .minus ? -speed : speed
        }
    }

    // When the input averages at most one point per 120 Hz refresh, distribute
    // the refill at the measured rate. Include any unfinished travel in the
    // duration so a new notch doesn't squeeze two steps into one interval.
    private mutating func pacingDuration(for distance: Double, at time: Double?) -> Double? {
        let previous = lastShortInput
        let limit = Self.shortDurationLimit * Self.pacingRate
        lastShortInput = distance <= limit ? time : nil
        guard let previous, let time = lastShortInput, impulseSize <= limit else { return nil }
        // Equal intervals must not alternate between pacing and coasting
        // because subtraction lost a low bit of the uptime timestamps.
        let interval = time - previous
        let minimum = max(1.0 / 30, distance / Self.pacingRate)
        guard interval + time.ulp >= minimum, time < previous + Self.burstGap else { return nil }
        // Do not compress a longer, sparse step into the tiny-step budget.
        // Allow one 60 Hz refresh per input point, never longer than the
        // observed interval for a complete, isolated refill.
        let durationLimit = max(Self.shortDurationLimit, distance / 60)
        // The last display tick can precede the new input. Preserve up to
        // one 60 Hz frame of unfinished travel at the same rate. Compressing
        // it into the next step makes rounding fire early, then skip a frame.
        let carry = max(0, impulseSize - distance) * interval / distance
        return min(durationLimit, interval) + min(1.0 / 60, carry)
    }

    public mutating func step(seconds: Double, smoothing: Double) -> Int32 {
        guard seconds > 0, seconds.isFinite else { return 0 }
        ageInput(seconds)
        guard remaining != 0 else { return 0 }
        // Keep the single-frame cap. Recover at most one extra quarter
        // interval per tick and never carry more than one capped step.
        let limit = 1.0 / 30
        let dt = min(limit, seconds + min(deferredTime, seconds / 4))
        deferredTime = min(limit, max(0, deferredTime + (seconds - dt)))
        return integrate(dt, smoothing: smoothing)
    }

    // After rounding the last point, monotone motion cannot emit another
    // packet. Keep the fractional budget available for a prompt refill.
    var needsFrame: Bool {
        remaining != 0 && (awaitingFirstPoint || abs(owed) >= 0.5)
    }

    mutating func advanceIdle(seconds: Double, smoothing: Double) {
        guard !needsFrame, seconds > 0 else { return }
        ageInput(seconds)
        guard remaining != 0 else { return }
        deferredTime = 0
        _ = integrate(seconds, smoothing: smoothing)
    }

    private mutating func ageInput(_ seconds: Double) {
        guard lastDirection != nil else { return }
        inputAge += seconds
        if !needsFrame && inputAge >= Self.burstGap { reset() }
    }

    private mutating func integrate(_ dt: Double, smoothing: Double) -> Int32 {
        let direction = remaining.sign
        // Keep the first point of a tiny impulse on its original 60 ms ramp.
        // Distribute the rest over a longer glide as smoothing increases.
        if segment == nil && awaitingFirstPoint && impulseSize <= Self.shortDistance {
            // The fixed onset consumes up to half of a two-point step. Give
            // that shorter tail more of the smoothing range at low settings.
            let fixedOnset = impulseSize <= 3
            let amount = min(1, max(0, smoothing))
            var blend = fixedOnset ? amount.squareRoot() : amount
            if !fixedOnset && lastShortInput != nil {
                // Only timestamped steps can transition into cadence pacing.
                // Nearest rounding can finish half a point early. Ease the
                // landing toward the refill window at moderate smoothing.
                let rest = 1 - amount
                blend = 1 - rest * rest * rest
            }
            let duration = Self.shortRamp + (Self.shortDurationLimit - Self.shortRamp) * blend
            segment = Segment(curve: fixedOnset ? .shortInput : .paced, distance: remaining,
                              speed: remaining / (fixedOnset ? Self.shortRamp : duration), duration: duration)
        }
        var segmentStep = dt
        if segment == nil {
            // Scale by the size at input, never by the decaying remainder.
            // Limit sparse final packets at high smoothing. The cap reaches
            // the longest preset time constant at 51 points.
            let weight = min(1, max(0, (impulseSize - Self.shortDistance) / 45))
            let tau = 0.035 + min(1, max(0, smoothing)) * 0.18 * weight
            let untilJoin = max(0, 1.75 * tau - coastTime)
            let coastStep = min(dt, untilJoin)
            advanceCoast(seconds: coastStep, omega: 2 / tau)
            coastTime += coastStep
            segmentStep -= coastStep
            if remaining.sign != direction || abs(remaining) < Double.leastNormalMagnitude {
                remaining = 0
            } else if dt >= untilJoin {
                segment = Segment(curve: .braking, distance: remaining, speed: velocity,
                                  duration: 1.5 * remaining / velocity)
            }
        }
        advanceSegment(seconds: segmentStep)

        let nearest = segment?.curve == .braking || segment?.curve == .paced || remaining == 0
        let rounding: FloatingPointRoundingRule = nearest ? .toNearestOrAwayFromZero : .towardZero
        let points = (owed - remaining).rounded(rounding)
        // Rounding ahead at the end of a segment can leave fractional credit.
        // Neither a refill nor a half-point tie should emit a backward packet.
        let emitted = direction == .minus ? min(0, points) : max(0, points)
        if emitted != 0 { awaitingFirstPoint = false }
        owed -= emitted
        // Retain the input timestamp even at exact integer endpoints. Carry
        // rounding credit within the burst, never velocity or time debt.
        if remaining == 0 || owed == 0 {
            let credit = owed
            let age = inputAge
            let previous = lastShortInput
            reset()
            if (credit != 0 || previous != nil) && age < Self.burstGap {
                lastShortInput = previous
                owed = credit
                inputAge = age
                lastDirection = direction
            }
        }
        return Int32(emitted)
    }

    private mutating func advanceSegment(seconds dt: Double) {
        guard var active = segment else { return }
        active.elapsed += dt
        let u = min(1, active.elapsed / active.duration)
        switch active.curve {
        case .shortInput:
            let onset = 1 / abs(active.speed)
            if active.elapsed <= onset || abs(active.distance) <= 1 {
                remaining = active.distance * max(0, 1 - active.elapsed / Self.shortRamp)
                velocity = active.speed
            } else {
                let tail = active.distance - (active.speed < 0 ? -1 : 1)
                velocity = tail / (active.duration - onset)
                remaining = velocity * max(0, active.duration - active.elapsed)
            }
        case .paced:
            remaining = active.distance * (1 - u)
            velocity = active.speed
        case .braking:
            // Integrated v(1-u²), factored to retain precision near the endpoint.
            remaining = active.distance * (1 - u) * (1 - u) * (1 + u / 2)
            velocity = active.speed * (1 - u * u)
        }
        segment = active
    }

    private mutating func advanceCoast(seconds dt: Double, omega: Double) {
        let decay = exp(-omega * dt)
        let accelerationTerm = omega * remaining - velocity
        remaining = (remaining + accelerationTerm * dt) * decay
        velocity = (velocity + omega * accelerationTerm * dt) * decay
    }
}
