import Foundation

/// Small JSON files in the App Group container, for data that is too big for UserDefaults (competition snapshots).
/// One file per record, so two screens writing at the same time never overwrite each other's data.
enum FileStore {
    private static func folder() -> URL? {
        let manager = FileManager.default
        var base = manager.containerURL(forSecurityApplicationGroupIdentifier: AppGroup.id)
        if base == nil {
            base = manager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        }
        guard let root = base else { return nil }
        let url = root.appendingPathComponent("VolleyPulse", isDirectory: true)
        if !manager.fileExists(atPath: url.path) {
            try? manager.createDirectory(at: url, withIntermediateDirectories: true)
        }
        return url
    }

    static func load<Value: Decodable>(_ type: Value.Type, name: String) -> Value? {
        guard let url = folder()?.appendingPathComponent(name + ".json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    static func save<Value: Encodable>(_ value: Value, name: String) {
        guard let url = folder()?.appendingPathComponent(name + ".json"),
              let data = try? JSONEncoder().encode(value) else { return }
        try? data.write(to: url, options: .atomic)
    }

    static func remove(name: String) {
        guard let url = folder()?.appendingPathComponent(name + ".json") else { return }
        try? FileManager.default.removeItem(at: url)
    }
}
