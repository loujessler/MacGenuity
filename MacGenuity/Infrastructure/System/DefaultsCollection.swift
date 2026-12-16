import Foundation

/// Recover independent records without writing anything during initialization.
@MainActor
final class DefaultsCollection {
    private struct Record<Value: Decodable>: Decodable {
        let value: Value?
        init(from decoder: Decoder) { value = try? Value(from: decoder) }
    }

    private let defaults: UserDefaults
    private let key: String
    private var needsBackup = false

    init(_ defaults: UserDefaults, key: String) {
        self.defaults = defaults
        self.key = key
    }

    func array<T: Decodable>() -> [T] {
        guard let records: [Record<T>] = load() else { return [] }
        let values = records.compactMap(\.value)
        needsBackup = records.count != values.count
        return values
    }

    func dictionary<T: Decodable>() -> [String: T] {
        guard let records: [String: Record<T>] = load() else { return [:] }
        let values = records.compactMapValues(\.value)
        needsBackup = records.count != values.count
        return values
    }

    private func load<T: Decodable>() -> T? {
        guard let raw = defaults.object(forKey: key) else { return nil }
        needsBackup = true
        guard let data = raw as? Data else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    func save<T: Encodable>(_ value: T) {
        do {
            let data = try JSONEncoder().encode(value)
            if needsBackup, let raw = defaults.object(forKey: key) {
                var backup = key + ".recovery"
                if defaults.object(forKey: backup) != nil { backup += "." + UUID().uuidString }
                defaults.set(raw, forKey: backup)
                guard let copy = defaults.object(forKey: backup) as? NSObject, copy.isEqual(raw) else {
                    NSLog("MacGenuity could not preserve unreadable settings. Save cancelled.")
                    return
                }
                NSLog("MacGenuity preserved unreadable settings in a recovery key.")
                needsBackup = false
            }
            defaults.set(data, forKey: key)
        } catch {
            NSLog("MacGenuity could not encode settings: %@", error.localizedDescription)
        }
    }
}
