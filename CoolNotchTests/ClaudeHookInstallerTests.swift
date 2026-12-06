import Foundation
import Testing
@testable import CoolNotch

/// Drives install and remove against a settings file in a temporary directory, never the real one.
@MainActor
struct ClaudeHookInstallerTests {
    private let folder: URL
    private let file: ClaudeSettingsFile
    private let installer: ClaudeHookInstaller
    private let original = """
        {
          "model": "opus",
          "hooks": {
            "Stop": [
              {
                "hooks": [
                  {
                    "type": "command",
                    "command": "say done"
                  }
                ]
              }
            ]
          }
        }

        """

    init() throws {
        folder = FileManager.default.temporaryDirectory
            .appending(path: "CoolNotchTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        file = ClaudeSettingsFile(url: folder.appending(path: "settings.json"))
        installer = ClaudeHookInstaller(file: file, socketPath: "/Users/me/CoolNotch/claude-hooks.sock")
    }

    private func fileText() throws -> String {
        try String(contentsOf: file.url, encoding: .utf8)
    }

    private func backupCount() throws -> Int {
        try FileManager.default.contentsOfDirectory(atPath: folder.path).count { $0.contains("coolnotch-backup") }
    }

    @Test func stateIsUnknownUntilTheFileIsRead() {
        #expect(installer.state == .unknown)

        installer.refresh()

        #expect(installer.state == .notInstalled)
    }

    @Test func installWritesTheHooksAndBacksUpTheOriginalOnce() throws {
        try Data(original.utf8).write(to: file.url)

        installer.install()
        installer.install()

        #expect(installer.state == .installed)
        #expect(installer.lastFailure == nil)
        #expect(try backupCount() == 1)
        #expect(try fileText().contains(#""command": "say done""#))
    }

    @Test func installCreatesAMissingFileWithoutABackup() throws {
        installer.install()

        #expect(installer.state == .installed)
        #expect(try backupCount() == 0)
    }

    @Test func removeRestoresTheOriginalText() throws {
        try Data(original.utf8).write(to: file.url)
        installer.install()

        installer.remove()

        #expect(installer.state == .notInstalled)
        #expect(try fileText() == original)
    }

    @Test func removeWithoutAFileCreatesNothing() throws {
        installer.remove()

        #expect(installer.state == .notInstalled)
        #expect(!FileManager.default.fileExists(atPath: file.url.path))
    }

    @Test func invalidSettingsAreReportedAndLeftUntouched() throws {
        try Data("{ // my settings\n}".utf8).write(to: file.url)

        installer.install()

        #expect(installer.state == .unreadable)
        #expect(installer.lastFailure?.contains("not valid JSON") == true)
        #expect(try fileText() == "{ // my settings\n}")
        #expect(try backupCount() == 0)
    }
}
