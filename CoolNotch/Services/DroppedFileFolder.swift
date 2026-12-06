import Foundation

/// A folder CoolNotch owns and fills with dropped content that was not a file yet. It is the only place
/// CoolNotch ever deletes from: a file the user dragged from disk is never inside it.
struct DroppedFileFolder: Equatable {
    /// Content kept in the tray. Lives next to the tray's JSON so it survives relaunches with it.
    static let tray = DroppedFileFolder(
        directory: AppIdentity.dataFolder.appending(path: "TrayDrops", directoryHint: .isDirectory)
    )
    /// Content on its way to AirDrop only. The system clears the temporary directory, so nothing is tracked.
    static let airDropStaging = DroppedFileFolder(
        directory: URL.temporaryDirectory.appending(path: "CoolNotch AirDrop", directoryHint: .isDirectory)
    )

    let directory: URL

    /// True for anything strictly inside the folder, however deep.
    func owns(_ fileURL: URL) -> Bool {
        Self.comparablePath(of: fileURL).hasPrefix(Self.comparablePath(of: directory) + "/")
    }

    /// Writes the file under its own name, or a numbered one when that name is taken.
    func write(_ file: DroppedFile) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let takenNames = try FileManager.default.contentsOfDirectory(atPath: directory.path(percentEncoded: false))
        let fileURL = directory.appending(path: DroppedFileName.unique(file.name, among: Set(takenNames)))
        try file.contents.write(to: fileURL, options: .atomic)
        return fileURL
    }

    /// Promised files are named by the app that writes them, so each drop gets its own subfolder and can
    /// never overwrite an earlier one.
    func makeSubfolder() throws -> URL {
        let subfolder = directory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: subfolder, withIntermediateDirectories: true)
        return subfolder
    }

    /// Deletes a file this folder owns, and the per-drop subfolder it leaves empty. Anything else is left alone.
    func delete(_ fileURL: URL) throws {
        guard owns(fileURL) else { return }
        try FileManager.default.removeItem(at: fileURL)
        let subfolder = fileURL.deletingLastPathComponent()
        guard owns(subfolder) else { return }
        if try FileManager.default.contentsOfDirectory(atPath: subfolder.path(percentEncoded: false)).isEmpty {
            try FileManager.default.removeItem(at: subfolder)
        }
    }

    func deleteEverything() throws {
        guard FileManager.default.fileExists(atPath: directory.path(percentEncoded: false)) else { return }
        try FileManager.default.removeItem(at: directory)
    }

    /// Symlinks resolved and no trailing slash, so `/var/…` and `/private/var/…` spell the same file.
    private static func comparablePath(of url: URL) -> String {
        let path = url.resolvingSymlinksInPath().path(percentEncoded: false)
        return path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
    }
}
