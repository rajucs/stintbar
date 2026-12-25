import Foundation

public enum ProjectName {
    public static let other = "Other"

    /// "Client A: homepage" belongs to "Client A".
    public static func of(label: String) -> String {
        let head = label.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false).first ?? ""
        let name = head.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? other : name
    }

    /// A readable name from a log folder such as "-Users-me-sites-my-app": the name of the project's folder.
    /// The log folder name replaces "/" and other signs with "-", so the real path is found by asking which
    /// folders exist. A folder that is gone keeps its path below home. Nothing inside a log is read for this.
    public static func of(
        logFolder: String,
        home: String = NSHomeDirectory(),
        isFolder: (String) -> Bool = ProjectName.folderExists
    ) -> String {
        let parts = logFolder.split(separator: "-", omittingEmptySubsequences: false).map(String.init)
        if parts.count > 1, parts[0].isEmpty,
           let name = lastFolder(Array(parts.dropFirst()), under: "", isFolder: isFolder) {
            return name
        }
        var name = logFolder
        let prefix = String(home.map { $0.isLetter || $0.isNumber ? $0 : "-" }) + "-"
        if name.hasPrefix(prefix) { name.removeFirst(prefix.count) }
        let trimmed = name.trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        return trimmed.isEmpty ? other : trimmed
    }

    public static func folderExists(_ path: String) -> Bool {
        var directory: ObjCBool = false
        return FileManager.default.fileExists(atPath: path, isDirectory: &directory) && directory.boolValue
    }

    private static func lastFolder(_ parts: [String], under path: String, isFolder: (String) -> Bool) -> String? {
        for length in 1...parts.count {
            for joiner in length == 1 ? ["-"] : ["-", "_", " ", "."] {
                let name = parts.prefix(length).joined(separator: joiner)
                if name.isEmpty { continue }
                let next = path + "/" + name
                guard isFolder(next) else { continue }
                if length == parts.count { return name }
                if let found = lastFolder(Array(parts.dropFirst(length)), under: next, isFolder: isFolder) {
                    return found
                }
            }
        }
        return nil
    }
}
