import Foundation

nonisolated enum ClaudeSettingsFileError: Error, Equatable {
    /// The document about to be written did not survive a round trip through Foundation's JSON parser.
    case producedInvalidJSON
}

/// Reads and rewrites Claude Code's user settings file. Every write is preceded by a timestamped copy of
/// the file as it was, so a bad edit can always be undone by hand.
nonisolated struct ClaudeSettingsFile: Sendable {
    let url: URL

    /// `~/.claude/settings.json`, where Claude Code keeps user-level settings.
    static var user: ClaudeSettingsFile {
        ClaudeSettingsFile(
            url: FileManager.default.homeDirectoryForCurrentUser
                .appending(path: ".claude", directoryHint: .isDirectory)
                .appending(path: "settings.json")
        )
    }

    /// Returns nil when the file does not exist yet. An empty file counts as an empty settings object.
    func read() throws -> OrderedJSON? {
        guard FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) else { return nil }
        let data = try Data(contentsOf: url)
        if data.allSatisfy({ $0 == 0x20 || $0 == 0x09 || $0 == 0x0A || $0 == 0x0D }) {
            return .object([])
        }
        return try OrderedJSON(parsing: data)
    }

    func write(_ settings: OrderedJSON, backupDate: Date = Date()) throws {
        let data = Data(settings.prettyPrinted().utf8)
        do {
            _ = try JSONSerialization.jsonObject(with: data)
        } catch {
            throw ClaudeSettingsFileError.producedInvalidJSON
        }
        // People keep this file in a dotfiles repository and link it into place; an atomic write to the link
        // itself would replace the link with a plain file.
        let target = url.resolvingSymlinksInPath()
        let fileManager = FileManager.default
        try fileManager.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        let targetPath = target.path(percentEncoded: false)
        guard fileManager.fileExists(atPath: targetPath) else {
            try data.write(to: target, options: .atomic)
            return
        }
        let permissions = try fileManager.attributesOfItem(atPath: targetPath)[.posixPermissions]
        try fileManager.copyItem(at: target, to: backupURL(at: backupDate))
        try data.write(to: target, options: .atomic)
        if let permissions {
            try fileManager.setAttributes([.posixPermissions: permissions], ofItemAtPath: targetPath)
        }
    }

    /// Next to the settings file, for example `settings.json.coolnotch-backup-20261129-193005-120`.
    func backupURL(at date: Date) -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss-SSS"
        return url.appendingPathExtension("coolnotch-backup-\(formatter.string(from: date))")
    }
}
