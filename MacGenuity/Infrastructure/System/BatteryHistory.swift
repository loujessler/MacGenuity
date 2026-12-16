//
//  BatteryHistory.swift
//  MacGenuity
//
//  Persists a rolling battery-percent timeline. Displayed in device settings.
//

import Foundation
import Combine

struct BatterySample: Codable, Identifiable, Equatable {
    let id: UUID
    let date: Date
    let percent: Int
    let isCharging: Bool

    init(date: Date, percent: Int, isCharging: Bool) {
        self.id = UUID()
        self.date = date
        self.percent = percent
        self.isCharging = isCharging
    }
}

@MainActor
final class BatteryHistory: ObservableObject {
    @Published private(set) var samples: [BatterySample] = []

    private let defaults: UserDefaults
    private var storage: DefaultsCollection?
    private var key: String?
    private let maxSamples = 10 * 60 * 2
    static let timeWindow: TimeInterval = 10 * 60 * 60
    private let logger: LoggerType

    init(defaults: UserDefaults = .standard, logger: LoggerType = FileLogger.shared) {
        self.defaults = defaults
        self.logger = logger
    }

    func selectDevice(_ fingerprint: DeviceFingerprint?, hasteID: Data? = nil) {
        let newKey = fingerprint.map { "batteryHistory.v2." + $0.preferenceKey(hasteID: hasteID) }
        guard newKey != key else { return }
        if let newKey, let fingerprint, hasteID != nil, defaults.object(forKey: newKey) == nil {
            let source = "batteryHistory.v2." + fingerprint.stableKey
            let owner = source + ".owner"
            if let raw = defaults.object(forKey: source),
               defaults.string(forKey: owner) == nil || defaults.string(forKey: owner) == newKey {
                defaults.set(newKey, forKey: owner)
                defaults.set(raw, forKey: newKey)
            }
        }
        key = newKey
        storage = newKey.map { DefaultsCollection(defaults, key: $0) }
        samples = retained(storage?.array() ?? [], at: Date())
    }

    private func retained(_ values: [BatterySample], at now: Date) -> [BatterySample] {
        Array(values.filter {
            (0...Self.timeWindow).contains(now.timeIntervalSince($0.date)) && (0...100).contains($0.percent)
        }.suffix(maxSamples))
    }

    /// Expire visible samples even when a sleeping mouse cannot report its charge.
    func refreshWindow(at now: Date = Date()) {
        guard samples.contains(where: { !(0...Self.timeWindow).contains(now.timeIntervalSince($0.date)) }) else { return }
        samples = retained(samples, at: now)
    }

    func record(percent: Int, isCharging: Bool, at date: Date = Date()) {
        guard key != nil else { return }
        guard (0...100).contains(percent) else {
            logger.warning(.battery, "Ignoring invalid battery percentage")
            return
        }
        // De-duplicate: skip recording if last sample is identical and < 60s old.
        if let last = samples.last,
           last.percent == percent,
           last.isCharging == isCharging,
           (0..<60).contains(date.timeIntervalSince(last.date)) { return }

        let sample = BatterySample(date: date, percent: percent, isCharging: isCharging)
        samples = retained(samples + [sample], at: date)
        storage?.save(samples)
    }

    var trend: BatteryTrend {
        guard samples.count >= 2 else { return .unknown }
        let last = samples.suffix(8)
        let first = last.first!.percent
        let final = last.last!.percent
        let delta = final - first
        if last.last!.isCharging { return .charging }
        if delta <= -2 { return .discharging }
        if delta >= 2 { return .rising }
        return .stable
    }
}

enum BatteryTrend {
    case charging, discharging, stable, rising, unknown

    var label: String {
        switch self {
        case .charging:    return String(localized: "Battery charging")
        case .discharging: return String(localized: "Battery discharging")
        case .stable:      return String(localized: "Battery stable")
        case .rising:      return String(localized: "Battery level rising")
        case .unknown:     return ""
        }
    }
}
