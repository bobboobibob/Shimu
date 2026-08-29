import AppKit

@MainActor
final class SystemAppearanceService: SystemAppearanceServicing {
    static let readModeScript = """
    tell application "System Events"
        get dark mode of appearance preferences
    end tell
    """

    static let setLightModeScript = """
    tell application "System Events"
        tell appearance preferences
            set dark mode to false
        end tell
    end tell
    """

    static let setDarkModeScript = """
    tell application "System Events"
        tell appearance preferences
            set dark mode to true
        end tell
    end tell
    """

    private let runner: any AppleScriptRunning
    private let appearanceNameProvider: () -> NSAppearance.Name?

    init(
        runner: any AppleScriptRunning,
        appearanceNameProvider: @escaping () -> NSAppearance.Name? = {
            NSApplication.shared.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua])
        }
    ) {
        self.runner = runner
        self.appearanceNameProvider = appearanceNameProvider
    }

    func currentMode() throws -> SystemAppearanceMode {
        switch appearanceNameProvider() {
        case .darkAqua:
            return .dark
        case .aqua:
            return .light
        default:
            break
        }

        do {
            return try runner.booleanResult(for: Self.readModeScript) ? .dark : .light
        } catch {
            throw map(error)
        }
    }

    func setMode(_ mode: SystemAppearanceMode) throws {
        do {
            let script = mode == .dark ? Self.setDarkModeScript : Self.setLightModeScript
            try runner.executeCommand(script)
        } catch {
            throw map(error)
        }
    }

    private func map(_ error: any Error) -> SystemAppearanceError {
        guard let runnerError = error as? AppleScriptRunnerError else {
            return .executionFailed
        }

        switch runnerError {
        case .malformedResult:
            return .malformedResult
        case .compilationFailed:
            return .executionFailed
        case .executionFailed(let number):
            switch number {
            case -1743:
                return .permissionDenied
            case -600, -609:
                return .systemEventsUnavailable
            default:
                return .executionFailed
            }
        }
    }
}
