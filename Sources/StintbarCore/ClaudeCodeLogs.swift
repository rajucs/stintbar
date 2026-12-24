import Foundation

/// Reads ONLY the timestamps of Claude Code session logs. Nothing else from a line is kept.
/// Files only grow, so each call reads just what was appended since the last one.
public actor ClaudeCodeLogs {
    private struct FileCache {
        var offset: UInt64 = 0
        var events: [Date] = []
    }

    private let root: URL
    private var cache: [String: FileCache] = [:]

    public init(root: URL = ClaudeCodeLogs.defaultRoot) {
        self.root = root
    }

    public static var defaultRoot: URL {
        let base = ProcessInfo.processInfo.environment["CLAUDE_CONFIG_DIR"].map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude")
        return base.appendingPathComponent("projects")
    }

    /// Timestamps at or after `since` by project folder name, from folders whose name contains `projectFilter`.
    public func events(since: Date, projectFilter: String) -> [String: [Date]] {
        let manager = FileManager.default
        let folders = (try? manager.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        var result: [String: [Date]] = [:]
        var seen: [String: FileCache] = [:]
        for folder in folders where projectFilter.isEmpty || folder.lastPathComponent.contains(projectFilter) {
            guard let files = manager.enumerator(
                at: folder, includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey])
            else { continue }
            for case let file as URL in files where file.pathExtension == "jsonl" {
                guard let values = try? file.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey]),
                      let modified = values.contentModificationDate, modified >= since,
                      let size = values.fileSize
                else { continue }
                var entry = cache[file.path] ?? FileCache()
                if UInt64(size) < entry.offset { entry = FileCache() }  // rewritten
                if UInt64(size) > entry.offset { Self.readNewLines(of: file, into: &entry, since: since) }
                entry.events.removeAll { $0 < since }
                seen[file.path] = entry
                if !entry.events.isEmpty { result[folder.lastPathComponent, default: []] += entry.events }
            }
        }
        cache = seen
        return result
    }

    private static let key = Data("\"timestamp\"".utf8)

    private static func readNewLines(of file: URL, into entry: inout FileCache, since: Date) {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return }
        defer { try? handle.close() }
        guard (try? handle.seek(toOffset: entry.offset)) != nil else { return }

        let precise = ISO8601DateFormatter()
        precise.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let plain = ISO8601DateFormatter()

        var pending = Data()
        while let chunk = try? handle.read(upToCount: 1 << 20), !chunk.isEmpty {
            pending.append(chunk)
            var lineStart = pending.startIndex
            while let newline = pending[lineStart...].firstIndex(of: 0x0A) {
                if let text = timestamp(in: pending[lineStart..<newline]),
                   let date = precise.date(from: text) ?? plain.date(from: text), date >= since {
                    entry.events.append(date)
                }
                entry.offset += UInt64(newline - lineStart + 1)
                lineStart = newline + 1
            }
            pending = Data(pending[lineStart...])  // a half-written line waits for the next read
        }
    }

    /// The value of the first `"timestamp": "..."` in the line.
    private static func timestamp(in line: Data) -> String? {
        var from = line.startIndex
        while let found = line.range(of: key, in: from..<line.endIndex) {
            var index = found.upperBound
            func skipSpaces() {
                while index < line.endIndex, line[index] == 0x20 || line[index] == 0x09 { index += 1 }
            }
            from = found.upperBound
            skipSpaces()
            guard index < line.endIndex, line[index] == UInt8(ascii: ":") else { continue }
            index += 1
            skipSpaces()
            guard index < line.endIndex, line[index] == UInt8(ascii: "\"") else { continue }
            index += 1
            guard let end = line[index...].firstIndex(of: UInt8(ascii: "\"")), end > index else { continue }
            return String(data: line[index..<end], encoding: .utf8)
        }
        return nil
    }
}
