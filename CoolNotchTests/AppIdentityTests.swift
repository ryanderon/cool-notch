import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct AppIdentityTests {
    @Test func theAppGoesByOneNameEverywhere() {
        #expect(AppIdentity.bundleIdentifier == "io.github.ryanderon.CoolNotch")
        #expect(AppIdentity.dataFolder.lastPathComponent == AppIdentity.folderName)
        #expect(AppIdentity.cacheFolder.lastPathComponent == AppIdentity.folderName)
        #expect(KeychainSecretStore.anthropicAPIKey.service == AppIdentity.bundleIdentifier)
        #expect(ClaudeHub.socketPath.contains(ClaudeHookConfiguration.socketMarker))
    }
}
