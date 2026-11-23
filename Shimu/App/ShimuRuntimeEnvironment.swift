import Foundation

enum ShimuRuntimeEnvironment {
    /// True when the app is only the host process for unit tests; it must not touch the user's real
    /// preferences or system wallpaper store.
    static var isHostingUnitTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }
}
