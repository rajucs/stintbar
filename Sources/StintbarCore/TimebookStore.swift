import Foundation

/// Reads and writes the one JSON file.
public struct TimebookStore: Sendable {
    public let file: URL

    public let settingsFile: URL

    public init(directory: URL) {
        file = directory.appendingPathComponent("data.json")
        settingsFile = directory.appendingPathComponent("settings.json")
    }

    public func loadSettings() -> Settings {
        guard let data = try? Data(contentsOf: settingsFile) else { return Settings() }
        return (try? JSONDecoder().decode(Settings.self, from: data)) ?? Settings()
    }

    public func save(_ settings: Settings) throws {
        try write(JSONEncoder().encode(settings), to: settingsFile)
    }

    /// An unreadable file is set aside (never overwritten) and an empty book is returned.
    public func load() -> Timebook {
        guard let data = try? Data(contentsOf: file) else { return Timebook() }
        if let book = try? JSONDecoder().decode(Timebook.self, from: data) { return book }
        let aside = file.deletingLastPathComponent()
            .appendingPathComponent("data.broken-\(Int(Date().timeIntervalSince1970)).json")
        try? FileManager.default.moveItem(at: file, to: aside)
        return Timebook()
    }

    public func save(_ book: Timebook) throws {
        try write(JSONEncoder().encode(book), to: file)
    }

    private func write(_ data: Data, to url: URL) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }
}
