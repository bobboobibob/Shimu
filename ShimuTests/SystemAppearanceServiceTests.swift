import Testing
@testable import Shimu

@Suite("系统外观服务")
@MainActor
struct SystemAppearanceServiceTests {
    @Test("读取当前模式不依赖自动化脚本")
    func readsCurrentModeWithoutAutomationScript() throws {
        // Given
        let runner = AppleScriptRunningSpyingStub()
        runner.booleanErrorToThrow = AppleScriptRunnerError.malformedResult
        let service = SystemAppearanceService(
            runner: runner,
            appearanceNameProvider: { .darkAqua }
        )

        // When
        let mode = try service.currentMode()

        // Then
        #expect(mode == .dark)
        #expect(runner.booleanScripts.isEmpty)
    }

    @Test("原生浅色外观映射为浅色模式")
    func mapsAquaToLightMode() throws {
        // Given
        let runner = AppleScriptRunningSpyingStub()
        let service = SystemAppearanceService(
            runner: runner,
            appearanceNameProvider: { .aqua }
        )

        // When
        let mode = try service.currentMode()

        // Then
        #expect(mode == .light)
        #expect(runner.booleanScripts.isEmpty)
    }

    @Test("原生读取不可用时脚本 true 映射为深色模式")
    func mapsTrueToDarkMode() throws {
        // Given
        let runner = AppleScriptRunningSpyingStub()
        runner.booleanResultToReturn = true
        let service = SystemAppearanceService(
            runner: runner,
            appearanceNameProvider: { nil }
        )

        // When
        let mode = try service.currentMode()

        // Then
        #expect(mode == .dark)
        #expect(runner.booleanScripts == [SystemAppearanceService.readModeScript])
    }

    @Test("原生读取不可用时脚本 false 映射为浅色模式")
    func mapsFalseToLightMode() throws {
        // Given
        let runner = AppleScriptRunningSpyingStub()
        runner.booleanResultToReturn = false
        let service = SystemAppearanceService(
            runner: runner,
            appearanceNameProvider: { nil }
        )

        // When
        let mode = try service.currentMode()

        // Then
        #expect(mode == .light)
    }

    @Test("浅色和深色只使用固定脚本")
    func usesFixedWriteScripts() throws {
        // Given
        let runner = AppleScriptRunningSpyingStub()
        let service = SystemAppearanceService(runner: runner)

        // When
        try service.setMode(.light)
        try service.setMode(.dark)

        // Then
        #expect(runner.commandScripts == [
            SystemAppearanceService.setLightModeScript,
            SystemAppearanceService.setDarkModeScript,
        ])
        #expect(runner.commandScripts.allSatisfy { !$0.contains("{{") })
    }

    @Test("-1743 映射为权限拒绝")
    func mapsAutomationDenial() {
        // Given
        let runner = AppleScriptRunningSpyingStub()
        runner.booleanErrorToThrow = AppleScriptRunnerError.executionFailed(number: -1743)
        let service = SystemAppearanceService(
            runner: runner,
            appearanceNameProvider: { nil }
        )

        // Then
        #expect(throws: SystemAppearanceError.permissionDenied) {
            try service.currentMode()
        }
    }

    @Test("System Events 不可用单独映射")
    func mapsSystemEventsUnavailable() {
        // Given
        let runner = AppleScriptRunningSpyingStub()
        runner.commandErrorToThrow = AppleScriptRunnerError.executionFailed(number: -600)
        let service = SystemAppearanceService(runner: runner)

        // Then
        #expect(throws: SystemAppearanceError.systemEventsUnavailable) {
            try service.setMode(.dark)
        }
    }

    @Test("返回值格式错误不会崩溃")
    func mapsMalformedResult() {
        // Given
        let runner = AppleScriptRunningSpyingStub()
        runner.booleanErrorToThrow = AppleScriptRunnerError.malformedResult
        let service = SystemAppearanceService(
            runner: runner,
            appearanceNameProvider: { nil }
        )

        // Then
        #expect(throws: SystemAppearanceError.malformedResult) {
            try service.currentMode()
        }
    }

    @Test("普通脚本错误不误报为权限拒绝")
    func mapsGeneralExecutionFailure() {
        // Given
        let runner = AppleScriptRunningSpyingStub()
        runner.commandErrorToThrow = AppleScriptRunnerError.executionFailed(number: -1708)
        let service = SystemAppearanceService(runner: runner)

        // Then
        #expect(throws: SystemAppearanceError.executionFailed) {
            try service.setMode(.light)
        }
    }
}
