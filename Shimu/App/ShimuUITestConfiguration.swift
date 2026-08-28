import Foundation

#if DEBUG
enum ShimuUITestConfiguration {
    static let scenarioKey = "SHIMU_UI_TEST_SCENARIO"

    static var scenario: String? {
        ProcessInfo.processInfo.environment[scenarioKey]
    }

    static var isEnabled: Bool {
        scenario != nil
    }
}
#endif
