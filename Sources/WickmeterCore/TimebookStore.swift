import Foundation

/// Reads and writes the one JSON file.
public struct TimebookStore: Sendable {
    public let file: URL

    public let settingsFile: URL

    public init(directory: URL) {
        file = directory.appendingPathComponent("data.json")
        settingsFile = directory.appendingPathComponent("settings.json")
    }

    public var historyFile: URL { file.deletingLastPathComponent().appendingPathComponent("history.json") }

    /// Like `load()`, an unreadable history is set aside, never overwritten.
    public func loadHistory() -> History {
        guard let data = try? Data(contentsOf: historyFile) else { return History() }
        if let history = try? JSONDecoder().decode(History.self, from: data) { return history }
        setAside(historyFile, as: "history")
        return History()
    }

    public func save(_ history: History) throws {
        try write(JSONEncoder().encode(history), to: historyFile)
    }

    private func setAside(_ url: URL, as name: String) {
        let aside = url.deletingLastPathComponent()
            .appendingPathComponent("\(name).broken-\(Int(Date().timeIntervalSince1970)).json")
        try? FileManager.default.moveItem(at: url, to: aside)
    }

    public func loadSettings() -> Settings {
        guard let data = try? Data(contentsOf: settingsFile) else { return Settings() }
        return (try? JSONDecoder().decode(Settings.self, from: data)) ?? Settings()
    }

    public func save(_ settings: Settings) throws {
        try write(JSONEncoder().encode(settings), to: settingsFile)
    }

    /// The app's data folder. The first start under the new name copies the data of "Stintbar" (0.1 and 0.2);
    /// the old folder is left as it was.
    public static func dataDirectory(in support: URL) -> URL {
        let current = support.appendingPathComponent("Wickmeter")
        let old = support.appendingPathComponent("Stintbar")
        let files = FileManager.default
        if !files.fileExists(atPath: current.path), files.fileExists(atPath: old.path) {
            do { try files.copyItem(at: old, to: current) } catch { return old }
        }
        return current
    }

    /// An unreadable file is set aside (never overwritten) and an empty book is returned.
    public func load() -> Timebook {
        guard let data = try? Data(contentsOf: file) else { return Timebook() }
        if let book = try? JSONDecoder().decode(Timebook.self, from: data) { return book }
        setAside(file, as: "data")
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
