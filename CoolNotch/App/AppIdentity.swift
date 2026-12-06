import Foundation

/// The names CoolNotch goes by on a Mac: its bundle identifier, and the folder its data lives in.
nonisolated enum AppIdentity {
    /// Matches `PRODUCT_BUNDLE_IDENTIFIER`; also the log subsystem and the keychain service.
    static let bundleIdentifier = "io.github.ryanderon.CoolNotch"
    static let folderName = "CoolNotch"

    /// `~/Library/Application Support/CoolNotch`: notes, to-dos, the tray, the pet, and the hook socket.
    static var dataFolder: URL {
        URL.applicationSupportDirectory.appending(path: folderName, directoryHint: .isDirectory)
    }

    /// `~/Library/Caches/CoolNotch`: only things that can be made again.
    static var cacheFolder: URL {
        URL.cachesDirectory.appending(path: folderName, directoryHint: .isDirectory)
    }
}
