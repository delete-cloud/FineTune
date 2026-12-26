import Foundation
import Testing

// Inspect the built host, not a fixture. An upstream merge must never silently
// change the update channel, even if Sparkle preferences already exist.
struct ForkUpdatePolicyTests {
    @Test func maintainedFeed() throws {
        let info = try #require(Bundle.main.infoDictionary)
        #expect(info["SUFeedURL"] as? String == "https://raw.githubusercontent.com/delete-cloud/FineTune/maintained/updates/appcast.xml")
        let key = try #require(info["SUPublicEDKey"] as? String)
        #expect(Data(base64Encoded: key)?.count == 32)
        #expect(info["SUVerifyUpdateBeforeExtraction"] as? Bool == true)
        #expect(info["SURequireSignedFeed"] as? Bool == true)
        #expect(info["SURequireFeedBundleIdentifier"] as? Bool == true)
        #expect(info["SUSignedFeedFailureExpirationInterval"] as? Int == 0)
        #expect(info["SUAllowsPackageUpdates"] as? Bool == false)
    }

    @Test func noSilentInstallation() throws {
        let info = try #require(Bundle.main.infoDictionary)
        #expect(info["SUEnableAutomaticChecks"] as? Bool == false)
        #expect(info["SUAutomaticallyUpdate"] as? Bool == false)
        #expect(info["SUAllowsAutomaticUpdates"] as? Bool == false)
    }
}
