import Foundation
import Testing
@testable import CoolNotch

/// Every test works in its own temporary directory; the real `~/.claude` is never touched.
@MainActor
struct ClaudeSettingsFileTests {
    private let directory: URL
    private let file: ClaudeSettingsFile
    private let backupDate = Date(timeIntervalSince1970: 1_800_000_000)

    init() throws {
        directory = FileManager.default.temporaryDirectory
            .appending(path: "CoolNotchTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        file = ClaudeSettingsFile(url: directory.appending(path: ".claude/settings.json"))
    }

    private func writeOriginal(_ text: String, to url: URL? = nil) throws {
        let url = url ?? file.url
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    private var sample: OrderedJSON {
        .object([.init(key: "model", value: .string("opus"))])
    }

    @Test func missingFileReadsAsNil() throws {
        #expect(try file.read() == nil)
    }

    @Test func emptyFileReadsAsAnEmptyObject() throws {
        try writeOriginal(" \n")

        #expect(try file.read() == .object([]))
    }

    @Test func invalidFileThrowsAndIsLeftAlone() throws {
        try writeOriginal("{ not json")

        #expect(throws: OrderedJSONError.self) {
            try file.read()
        }
        #expect(try String(contentsOf: file.url, encoding: .utf8) == "{ not json")
    }

    @Test func writingAMissingFileCreatesItWithoutABackup() throws {
        try file.write(sample, backupDate: backupDate)

        let folder = file.url.deletingLastPathComponent().path
        #expect(try file.read() == sample)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder) == ["settings.json"])
    }

    @Test func writingOverAFileBacksUpTheOriginalFirst() throws {
        try writeOriginal(#"{"old":true}"#)

        try file.write(sample, backupDate: backupDate)

        let backup = file.backupURL(at: backupDate)
        #expect(backup.lastPathComponent.hasPrefix("settings.json.coolnotch-backup-"))
        #expect(backup.deletingLastPathComponent() == file.url.deletingLastPathComponent())
        #expect(try String(contentsOf: backup, encoding: .utf8) == #"{"old":true}"#)
        #expect(try file.read() == sample)
    }

    @Test func writingKeepsTheFilePermissions() throws {
        try writeOriginal("{}")
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.url.path)

        try file.write(sample, backupDate: backupDate)

        let permissions = try FileManager.default.attributesOfItem(atPath: file.url.path)[.posixPermissions] as? Int
        #expect(permissions == 0o600)
    }

    @Test func writingThroughASymbolicLinkKeepsTheLink() throws {
        let target = directory.appending(path: "dotfiles/settings.json")
        try writeOriginal("{}", to: target)
        let folder = file.url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: file.url, withDestinationURL: target)

        try file.write(sample, backupDate: backupDate)

        let linkType = try FileManager.default.attributesOfItem(atPath: file.url.path)[.type] as? FileAttributeType
        #expect(linkType == .typeSymbolicLink)
        #expect(try String(contentsOf: target, encoding: .utf8) == sample.prettyPrinted())
        #expect(FileManager.default.fileExists(atPath: file.backupURL(at: backupDate).path))
    }
}
