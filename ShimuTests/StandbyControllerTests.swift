import CoreGraphics
import Foundation
import Testing
@testable import Shimu

@Suite("值守模式")
@MainActor
struct StandbyControllerTests {
    private struct Context {
        let controller: StandbyController
        let power: SystemPowerControllingSpyingStub
        let brightness: BuiltInBrightnessControllingSpyingStub
        let externalDisplays: ExternalDisplayControllingSpyingStub
        let snapshotStore: StandbySnapshotStoringSpyingStub
        let exitShortcut: StandbyExitShortcutMonitoringSpyingStub
        let eventLog: StandbyEventLog
    }

    /// Built-in display 1 at brightness 0.5 with auto-brightness on, plus external display 3.
    private let originalSnapshot = StandbySnapshot(
        builtInDisplay: StandbySnapshot.BuiltInDisplayState(
            displayID: 1,
            brightness: 0.5,
            isAutoBrightnessEnabled: true
        ),
        disabledDisplayIDs: [3]
    )

    private func makeContext() -> Context {
        let eventLog = StandbyEventLog()
        let power = SystemPowerControllingSpyingStub()
        power.eventLog = eventLog
        let brightness = BuiltInBrightnessControllingSpyingStub()
        brightness.eventLog = eventLog
        let externalDisplays = ExternalDisplayControllingSpyingStub()
        externalDisplays.eventLog = eventLog
        let snapshotStore = StandbySnapshotStoringSpyingStub()
        snapshotStore.eventLog = eventLog
        let exitShortcut = StandbyExitShortcutMonitoringSpyingStub()
        exitShortcut.eventLog = eventLog
        let controller = StandbyController(
            power: power,
            brightness: brightness,
            externalDisplays: externalDisplays,
            snapshotStore: snapshotStore,
            exitShortcut: exitShortcut
        )
        return Context(
            controller: controller,
            power: power,
            brightness: brightness,
            externalDisplays: externalDisplays,
            snapshotStore: snapshotStore,
            exitShortcut: exitShortcut,
            eventLog: eventLog
        )
    }

    @Test("进入值守前先记下原来的亮度和显示器")
    func dimmedSavesSnapshotBeforeChangingDisplays() async {
        // Given
        let context = makeContext()

        // When
        await context.controller.enter()

        // Then
        #expect(context.eventLog.events == [
            "snapshot.save",
            "power.hold",
            "autoBrightness.set(false)",
            "brightness.set(0.0)",
            "displays.disable([3])",
            "snapshot.save",
            "shortcut.start"
        ])
        #expect(context.snapshotStore.storedSnapshot == originalSnapshot)
        #expect(context.controller.state == .active)
        #expect(context.controller.presentedIssue == nil)
    }

    @Test("结束值守时先恢复外接显示器，再恢复亮度")
    func exitRestoresDisplaysBeforeBrightness() async {
        // Given
        let context = makeContext()
        await context.controller.enter()
        let eventCountBeforeExit = context.eventLog.events.count

        // When
        await context.controller.exit()

        // Then
        #expect(Array(context.eventLog.events.dropFirst(eventCountBeforeExit)) == [
            "shortcut.stop",
            "displays.enable([3])",
            "brightness.set(0.5)",
            "autoBrightness.set(true)",
            "power.release",
            "snapshot.clear"
        ])
        #expect(context.controller.state == .inactive)
        #expect(context.snapshotStore.storedSnapshot == nil)
        #expect(!context.power.isHoldingAwake)
    }

    @Test("原本没开自动亮度时不改动自动亮度")
    func keepsAutoBrightnessUntouchedWhenItWasOff() async {
        // Given
        let context = makeContext()
        context.brightness.isAutoBrightnessEnabledToReturn = false

        // When
        await context.controller.enter()
        await context.controller.exit()

        // Then
        #expect(context.brightness.setAutoBrightnessCalls.isEmpty)
        #expect(context.brightness.setBrightnessCalls == [0, 0.5])
    }

    @Test("没有内建屏幕时不断开外接显示器")
    func refusesToDisableExternalDisplaysWithoutBuiltInDisplay() async {
        // Given
        let context = makeContext()
        context.brightness.builtInDisplayIDToReturn = nil

        // When
        await context.controller.enter()

        // Then
        #expect(context.externalDisplays.disableCalls.isEmpty)
        #expect(context.controller.state == .inactive)
        #expect(context.controller.presentedIssue == .nothingToReduce)
        #expect(!context.power.isHoldingAwake)
        #expect(context.snapshotStore.storedSnapshot == nil)
    }

    @Test("外接显示器没断开时仍进入值守并提示")
    func staysDimmedWhenExternalDisplaysStayOn() async {
        // Given
        let context = makeContext()
        context.externalDisplays.disabledIDsToReturn = []

        // When
        await context.controller.enter()

        // Then
        #expect(context.controller.state == .active)
        #expect(context.controller.presentedIssue == .externalDisplaysStillOn)
        #expect(context.snapshotStore.storedSnapshot?.disabledDisplayIDs == [])
    }

    @Test("亮度没调低时仍断开外接显示器并提示")
    func staysDimmedWhenBrightnessCannotChange() async {
        // Given
        let context = makeContext()
        context.brightness.isAutoBrightnessEnabledToReturn = nil
        context.brightness.setBrightnessResultToReturn = false

        // When
        await context.controller.enter()

        // Then
        #expect(context.controller.state == .active)
        #expect(context.controller.presentedIssue == .brightnessUnchanged)
        #expect(context.snapshotStore.storedSnapshot?.builtInDisplay == nil)
        #expect(context.snapshotStore.storedSnapshot?.disabledDisplayIDs == [3])
    }

    @Test("恢复不完整时保留没恢复的部分并提示")
    func keepsUnrestoredPartsAfterIncompleteExit() async {
        // Given
        let context = makeContext()
        await context.controller.enter()
        context.externalDisplays.stillDisabledIDsToReturn = [3]

        // When
        await context.controller.exit()

        // Then
        #expect(context.snapshotStore.storedSnapshot == StandbySnapshot(
            builtInDisplay: nil,
            disabledDisplayIDs: [3]
        ))
        #expect(context.controller.presentedIssue == .restoreIncomplete)
        #expect(context.controller.state == .inactive)
        #expect(!context.power.isHoldingAwake)
    }

    @Test("启动时按残留的记录恢复")
    func recoversLeftoverSnapshotOnLaunch() async {
        // Given
        let context = makeContext()
        context.snapshotStore.storedSnapshot = originalSnapshot

        // When
        await context.controller.recoverIfNeeded()

        // Then
        #expect(context.externalDisplays.enableCalls == [[3]])
        #expect(context.brightness.setBrightnessCalls == [0.5])
        #expect(context.brightness.setAutoBrightnessCalls == [true])
        #expect(context.snapshotStore.storedSnapshot == nil)
        #expect(context.controller.state == .inactive)
        #expect(context.controller.presentedIssue == nil)
    }

    @Test("启动时恢复再次失败就放弃并提示")
    func givesUpAfterFailedRecovery() async {
        // Given
        let context = makeContext()
        context.snapshotStore.storedSnapshot = originalSnapshot
        context.externalDisplays.stillDisabledIDsToReturn = [3]

        // When
        await context.controller.recoverIfNeeded()

        // Then
        #expect(context.snapshotStore.storedSnapshot == nil)
        #expect(context.controller.presentedIssue == .restoreIncomplete)
    }

    @Test("没有残留记录时启动不碰系统设置")
    func recoveryWithoutSnapshotTouchesNothing() async {
        // Given
        let context = makeContext()

        // When
        await context.controller.recoverIfNeeded()

        // Then
        #expect(context.eventLog.events.isEmpty)
        #expect(context.controller.state == .inactive)
    }

    @Test("切换进行中再次开始会被忽略")
    func ignoresStartWhileEntering() async {
        // Given
        let context = makeContext()
        let gate = AsyncGate()
        context.externalDisplays.disableHandler = { displayIDs in
            await gate.wait()
            return displayIDs
        }
        let entering = Task {
            await context.controller.enter()
        }
        await gate.waitUntilOccupied()

        // When
        await context.controller.enter()

        // Then
        #expect(context.controller.state == .entering)
        #expect(context.power.holdAwakeCallCount == 1)
        #expect(context.externalDisplays.disableCalls.count == 1)
        await gate.open()
        await entering.value
        #expect(context.controller.state == .active)
    }

    @Test("未值守时结束不做任何事")
    func exitWhileInactiveDoesNothing() async {
        // Given
        let context = makeContext()

        // When
        await context.controller.exit()

        // Then
        #expect(context.eventLog.events.isEmpty)
    }

    @Test("上次恢复未完成时保留原快照")
    func preservesPendingRecoveryWhenStartingAgain() async {
        // Given
        let context = makeContext()
        context.snapshotStore.storedSnapshot = originalSnapshot

        // When
        await context.controller.enter()

        // Then
        #expect(context.snapshotStore.storedSnapshot == originalSnapshot)
        #expect(context.controller.presentedIssue == .restoreIncomplete)
        #expect(context.controller.state == .inactive)
        #expect(context.power.holdAwakeCallCount == 0)
    }

    @Test("值守开始后可以连按三下 Esc 退出")
    func enablesExitShortcutWhileActive() async {
        // Given
        let context = makeContext()

        // When
        await context.controller.enter()

        // Then
        #expect(context.exitShortcut.isListening)
        #expect(context.controller.isExitShortcutEnabled)
    }

    @Test("连按三下 Esc 恢复原来的亮度和显示器")
    func shortcutEndsStandby() async {
        // Given
        let context = makeContext()
        await context.controller.enter()

        // When
        context.exitShortcut.trigger()
        await context.controller.waitForPendingShortcutExit()

        // Then
        #expect(context.controller.state == .inactive)
        #expect(context.externalDisplays.enableCalls == [[3]])
        #expect(context.brightness.setBrightnessCalls == [0, 0.5])
        #expect(!context.power.isHoldingAwake)
        #expect(!context.exitShortcut.isListening)
        #expect(!context.controller.isExitShortcutEnabled)
    }

    @Test("无法监听按键时仍进入值守并提示")
    func warnsWhenExitShortcutCannotStart() async {
        // Given
        let context = makeContext()
        context.exitShortcut.startResultToReturn = false

        // When
        await context.controller.enter()

        // Then
        #expect(context.controller.state == .active)
        #expect(!context.controller.isExitShortcutEnabled)
        #expect(context.controller.presentedIssue == .exitShortcutUnavailable)
    }

    @Test("没能开始值守时不监听按键")
    func skipsExitShortcutWhenNothingChanged() async {
        // Given
        let context = makeContext()
        context.brightness.builtInDisplayIDToReturn = nil

        // When
        await context.controller.enter()

        // Then
        #expect(context.exitShortcut.startCallCount == 0)
        #expect(!context.controller.isExitShortcutEnabled)
    }

    @Test("请求按键权限交给系统")
    func forwardsAuthorizationRequest() {
        // Given
        let context = makeContext()

        // When
        context.controller.requestExitShortcutAuthorization()

        // Then
        #expect(context.exitShortcut.requestAuthorizationCallCount == 1)
    }
}
