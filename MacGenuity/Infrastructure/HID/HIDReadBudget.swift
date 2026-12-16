import Foundation

/// A separate serial queue keeps blocking IOKit calls off Swift's cooperative
/// pool without introducing actor suspension points between HID packets.
final class HIDExecutor: SerialExecutor {
    private let queue = DispatchQueue(label: "io.github.loujessler.macgenuity.hid", qos: .userInitiated)

    func asUnownedSerialExecutor() -> UnownedSerialExecutor { UnownedSerialExecutor(ordinary: self) }

    func enqueue(_ job: UnownedJob) {
        queue.async { job.runSynchronously(on: self.asUnownedSerialExecutor()) }
    }
}

struct HIDReadBudget {
    private let deadline: DispatchTime

    init(milliseconds: Int = 6_000, start: DispatchTime = .now()) {
        deadline = start + .milliseconds(milliseconds)
    }

    func timeout(maximum: Int = 1_500, now: DispatchTime = .now()) throws -> Int {
        try Task.checkCancellation()
        guard now < deadline else { throw HIDError.readTimeout }
        let remaining = (deadline.uptimeNanoseconds - now.uptimeNanoseconds) / 1_000_000
        guard remaining > 0 else { throw HIDError.readTimeout }
        return min(Int(remaining), maximum)
    }
}
