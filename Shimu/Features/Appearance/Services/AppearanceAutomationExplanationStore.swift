import Foundation

@MainActor
final class AppearanceAutomationExplanationStore: AppearanceAutomationExplanationStoring {
    private let defaults: UserDefaults
    private let key = "hasExplainedAppearanceAutomation.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var hasExplained: Bool {
        get { defaults.bool(forKey: key) }
        set { defaults.set(newValue, forKey: key) }
    }
}
