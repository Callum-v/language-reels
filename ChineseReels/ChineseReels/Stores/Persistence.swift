import Foundation

/// Tiny JSON-file persistence in the app's Documents folder.
enum Persistence {
    /// Files are written here, one after the other, so a swipe never waits for the disk.
    private static let queue = DispatchQueue(label: "persistence", qos: .utility)
    static func later(_ work: @escaping () -> Void) { queue.async(execute: work) }

    static func url(_ name: String) -> URL {
        URL.documentsDirectory.appending(path: name)
    }

    /// Returns nil when the file is missing. If it exists but can't be decoded, it is moved
    /// aside as `<name>.corrupt-<timestamp>` (so the next save can't destroy it) and nil is returned.
    static func load<T: Decodable>(_ type: T.Type, from name: String) -> T? {
        let fileURL = url(name)
        queue.sync {}   // what was saved just before
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601
        do {
            return try d.decode(T.self, from: data)
        } catch {
            let stamp = Int(Date().timeIntervalSince1970)
            let aside = url("\(name).corrupt-\(stamp)")
            try? FileManager.default.moveItem(at: fileURL, to: aside)
            return nil
        }
    }

    static func save<T: Encodable>(_ value: T, to name: String) {
        later {
            let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601
            guard let data = try? e.encode(value) else { return }
            try? data.write(to: url(name), options: .atomic)
        }
    }
}
