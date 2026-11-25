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
        let externalBrightness: ExternalBrightnessControllingSpyingStub
        let gamma: DisplayGammaControllingSpyingStub
        let displayChanges: DisplayChangeMonitoringSpyingStub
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
        let externalBrightness = ExternalBrightnessControllingSpyingStub()
        externalBrightness.eventLog = eventLog
        let gamma = DisplayGammaControllingSpyingStub()
        gamma.eventLog = eventLog
        let displayChanges = DisplayChangeMonitoringSpyingStub()
        let snapshotStore = StandbySnapshotStoringSpyingStub()
        snapshotStore.eventLog = eventLog
        let exitShortcut = StandbyExitShortcutMonitoringSpyingStub()
        exitShortcut.eventLog = eventLog
        let controller = StandbyController(
            power: power,
            brightness: brightness,
            externalDisplays: externalDisplays,
            externalBrightness: externalBrightness,
            gamma: gamma,
            displayChanges: displayChanges,
            snapshotStore: snapshotStore,
            exitShortcut: exitShortcut,
            displayChangeSettleDelay: .zero,
            colorDimmingCheckInterval: .seconds(3600),
            displayChangeBurstDuration: .zero
        )
        controller.startMonitoringDisplays()
        return Context(
            controller: controller,
            power: power,
            brightness: brightness,
            externalDisplays: externalDisplays,
            externalBrightness: externalBrightness,
            gamma: gamma,
            displayChanges: displayChanges,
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
        await context.controller.enter(.disconnectExternal)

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
        await context.controller.enter(.disconnectExternal)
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
        await context.controller.enter(.disconnectExternal)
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
        await context.controller.enter(.disconnectExternal)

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
        await context.controller.enter(.disconnectExternal)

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
        await context.controller.enter(.disconnectExternal)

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
        await context.controller.enter(.disconnectExternal)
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
        #expect(context.eventLog.events.contains("gamma.announce"))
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
            await context.controller.enter(.disconnectExternal)
        }
        await gate.waitUntilOccupied()

        // When
        await context.controller.enter(.disconnectExternal)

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

    @Test("上次恢复未完成且再次恢复失败时不开始值守")
    func preservesPendingRecoveryWhenStartingAgain() async {
        // Given
        let context = makeContext()
        context.snapshotStore.storedSnapshot = originalSnapshot
        context.externalDisplays.stillDisabledIDsToReturn = [3]
        context.brightness.setBrightnessResultToReturn = false

        // When
        await context.controller.enter(.disconnectExternal)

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
        await context.controller.enter(.disconnectExternal)

        // Then
        #expect(context.exitShortcut.isListening)
        #expect(context.controller.isExitShortcutEnabled)
    }

    @Test("连按三下 Esc 恢复原来的亮度和显示器")
    func shortcutEndsStandby() async {
        // Given
        let context = makeContext()
        await context.controller.enter(.disconnectExternal)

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
        await context.controller.enter(.disconnectExternal)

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
        await context.controller.enter(.disconnectExternal)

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

    @Test("上次恢复未完成时先重试恢复，成功后照常开始")
    func retriesLeftoverRestoreBeforeStarting() async {
        // Given
        let context = makeContext()
        context.snapshotStore.storedSnapshot = originalSnapshot

        // When
        await context.controller.enter(.disconnectExternal)

        // Then
        #expect(context.externalDisplays.enableCalls == [[3]])
        #expect(context.brightness.setBrightnessCalls == [0.5, 0])
        #expect(context.controller.state == .active)
        #expect(context.controller.presentedIssue == nil)
    }

    // MARK: - 全部调暗

    /// Built-in display 1 at 0.5 with auto-brightness on, external display 3 at DDC brightness 60.
    private let dimAllSnapshot = StandbySnapshot(
        builtInDisplay: StandbySnapshot.BuiltInDisplayState(
            displayID: 1,
            brightness: 0.5,
            isAutoBrightnessEnabled: true
        ),
        disabledDisplayIDs: [],
        dimmedExternalDisplays: [StandbySnapshot.ExternalDisplayState(displayID: 3, brightness: 60)]
    )

    @Test("全部调暗时先记下亮度，再把两块屏都调到最暗")
    func dimAllRecordsThenDimsEveryDisplay() async {
        // Given
        let context = makeContext()

        // When
        await context.controller.enter(.dimAll)

        // Then
        #expect(context.eventLog.events == [
            "power.hold",
            "snapshot.save",
            "autoBrightness.set(false)",
            "brightness.set(0.0)",
            "ddc.set(3, 0)",
            "gamma.dim(3)",
            "shortcut.start"
        ])
        #expect(context.snapshotStore.storedSnapshot == dimAllSnapshot)
        #expect(context.externalDisplays.disableCalls.isEmpty)
        #expect(context.controller.state == .active)
        #expect(context.controller.mode == .dimAll)
        #expect(context.controller.presentedIssue == nil)
    }

    @Test("全部调暗结束后恢复两块屏的亮度")
    func dimAllExitRestoresEveryDisplay() async {
        // Given
        let context = makeContext()
        await context.controller.enter(.dimAll)
        let eventCountBeforeExit = context.eventLog.events.count

        // When
        await context.controller.exit()

        // Then
        #expect(Array(context.eventLog.events.dropFirst(eventCountBeforeExit)) == [
            "shortcut.stop",
            "gamma.restore(3)",
            "ddc.set(3, 60)",
            "brightness.set(0.5)",
            "autoBrightness.set(true)",
            "gamma.announce",
            "power.release",
            "snapshot.clear"
        ])
        #expect(context.controller.state == .inactive)
        #expect(context.controller.mode == nil)
    }

    @Test("合盖时只调暗外接屏，开盖后内建屏也调到最暗并继续值守")
    func dimAllDimsBuiltInDisplayWhenLidOpens() async {
        // Given
        let context = makeContext()
        context.displayChanges.activeDisplayIDsToReturn = [3]
        await context.controller.enter(.dimAll)
        #expect(context.brightness.setBrightnessCalls.isEmpty)
        #expect(context.snapshotStore.storedSnapshot?.builtInDisplay == nil)

        // When
        context.displayChanges.activeDisplayIDsToReturn = [1, 3]
        context.displayChanges.trigger()
        await context.controller.waitForPendingDisplayChange()

        // Then
        #expect(!context.brightness.setBrightnessCalls.isEmpty)
        #expect(context.brightness.setBrightnessCalls.allSatisfy { $0 == 0 })
        #expect(context.brightness.setAutoBrightnessCalls.allSatisfy { !$0 })
        #expect(context.snapshotStore.storedSnapshot == dimAllSnapshot)
        #expect(context.controller.state == .active)
    }

    @Test("开盖瞬间立刻压暗内建屏和外接屏画面，不等一秒")
    func dimAllRedimsImmediatelyWhenLidOpens() async {
        // Given
        let context = makeContext()
        context.displayChanges.activeDisplayIDsToReturn = [3]
        await context.controller.enter(.dimAll)
        let gammaCallCount = context.gamma.dimCallCount

        // When
        context.displayChanges.activeDisplayIDsToReturn = [1, 3]
        context.displayChanges.trigger()

        // Then
        #expect(context.brightness.setBrightnessCalls == [0])
        #expect(context.brightness.setAutoBrightnessCalls == [false])
        #expect(context.gamma.dimCallCount == gammaCallCount + 1)
        #expect(context.snapshotStore.storedSnapshot?.builtInDisplay == dimAllSnapshot.builtInDisplay)
        await context.controller.waitForPendingDisplayChange()
    }

    @Test("开盖后已经调暗的内建屏不重复写亮度")
    func quickRedimSkipsBuiltInDisplayAlreadyDark() async {
        // Given
        let context = makeContext()
        await context.controller.enter(.dimAll)
        context.brightness.brightnessToReturn = 0
        let setCallCount = context.brightness.setBrightnessCalls.count

        // When
        context.displayChanges.trigger()

        // Then
        #expect(context.brightness.setBrightnessCalls.count == setCallCount)
        #expect(context.snapshotStore.storedSnapshot == dimAllSnapshot)
        await context.controller.waitForPendingDisplayChange()
    }

    @Test("屏幕变化后重新压暗，但不覆盖记下的原亮度")
    func dimAllRedimsWithoutRereadingOriginalBrightness() async {
        // Given
        let context = makeContext()
        await context.controller.enter(.dimAll)
        context.externalBrightness.brightnessByDisplayID = [3: 0]

        // When
        context.displayChanges.trigger()
        await context.controller.waitForPendingDisplayChange()

        // Then
        #expect(context.externalBrightness.readDisplayIDs == [3])
        #expect(context.eventLog.events.filter { $0 == "ddc.set(3, 0)" }.count == 2)
        #expect(context.snapshotStore.storedSnapshot == dimAllSnapshot)
    }

    @Test("合盖时结束值守，内建屏的亮度等开盖后再恢复")
    func dimAllDefersBuiltInRestoreUntilLidOpens() async {
        // Given
        let context = makeContext()
        await context.controller.enter(.dimAll)
        context.displayChanges.activeDisplayIDsToReturn = [3]
        context.displayChanges.trigger()
        await context.controller.waitForPendingDisplayChange()

        // When
        await context.controller.exit()

        // Then
        #expect(context.controller.state == .inactive)
        #expect(context.controller.presentedIssue == nil)
        #expect(context.snapshotStore.storedSnapshot == StandbySnapshot(
            builtInDisplay: dimAllSnapshot.builtInDisplay,
            disabledDisplayIDs: []
        ))
        #expect(!context.power.isHoldingAwake)

        // When
        context.displayChanges.activeDisplayIDsToReturn = [1, 3]
        context.displayChanges.trigger()
        await context.controller.waitForPendingDisplayChange()

        // Then
        #expect(context.brightness.setBrightnessCalls == [0, 0.5])
        #expect(context.brightness.setAutoBrightnessCalls == [false, true])
        #expect(context.snapshotStore.storedSnapshot == nil)
        #expect(context.controller.state == .inactive)
    }

    @Test("合盖结束后再次开始，沿用内建屏最初的亮度")
    func dimAllKeepsPendingOriginalBrightnessWhenStartingAgain() async {
        // Given
        let context = makeContext()
        context.displayChanges.activeDisplayIDsToReturn = [3]
        context.snapshotStore.storedSnapshot = StandbySnapshot(
            builtInDisplay: dimAllSnapshot.builtInDisplay,
            disabledDisplayIDs: []
        )
        context.brightness.brightnessToReturn = 0

        // When
        await context.controller.enter(.dimAll)
        context.displayChanges.activeDisplayIDsToReturn = [1, 3]
        context.displayChanges.trigger()
        await context.controller.waitForPendingDisplayChange()

        // Then
        #expect(context.controller.state == .active)
        #expect(context.controller.presentedIssue == nil)
        #expect(context.snapshotStore.storedSnapshot == dimAllSnapshot)
    }

    @Test("外接屏不支持 DDC 时只压暗画面，照常值守")
    func dimAllFallsBackToColorDimmingWithoutDDC() async {
        // Given
        let context = makeContext()
        context.externalBrightness.brightnessByDisplayID = [:]

        // When
        await context.controller.enter(.dimAll)

        // Then
        #expect(context.controller.state == .active)
        #expect(context.controller.presentedIssue == nil)
        #expect(context.gamma.dimmedDisplayIDs == [3])
        #expect(!context.eventLog.events.contains { $0.hasPrefix("ddc.set") })
        #expect(context.snapshotStore.storedSnapshot?.dimmedExternalDisplays == [])
    }

    @Test("外接屏背光和画面都调不暗时仍开始值守并提示")
    func dimAllWarnsWhenExternalDisplayCannotDim() async {
        // Given
        let context = makeContext()
        context.externalBrightness.brightnessByDisplayID = [:]
        context.gamma.dimResultToReturn = false

        // When
        await context.controller.enter(.dimAll)

        // Then
        #expect(context.controller.state == .active)
        #expect(context.controller.presentedIssue == .externalBrightnessUnchanged)
        #expect(context.brightness.setBrightnessCalls == [0])
    }

    @Test("画面压暗被别的软件重置后重新压暗")
    func dimAllReappliesColorDimming() async {
        // Given
        let context = makeContext()
        await context.controller.enter(.dimAll)
        let dimCallCount = context.gamma.dimCallCount

        // When
        context.controller.reapplyColorDimming()

        // Then
        #expect(context.gamma.dimCallCount == dimCallCount + 1)
    }

    @Test("结束值守后不再重新压暗画面")
    func colorDimmingStopsAfterExit() async {
        // Given
        let context = makeContext()
        await context.controller.enter(.dimAll)
        await context.controller.exit()
        let dimCallCount = context.gamma.dimCallCount

        // When
        context.controller.reapplyColorDimming()

        // Then
        #expect(context.gamma.dimCallCount == dimCallCount)
        #expect(context.gamma.dimmedDisplayIDs.isEmpty)
    }

    @Test("一块屏都没调暗时不开始值守")
    func dimAllGivesUpWhenNothingDims() async {
        // Given
        let context = makeContext()
        context.displayChanges.activeDisplayIDsToReturn = [3]
        context.externalBrightness.setBrightnessResultToReturn = false
        context.gamma.dimResultToReturn = false

        // When
        await context.controller.enter(.dimAll)

        // Then
        #expect(context.controller.state == .inactive)
        #expect(context.controller.presentedIssue == .restoreIncomplete)
        #expect(!context.power.isHoldingAwake)
        #expect(!context.exitShortcut.isListening)
    }

    @Test("合盖时不能断开外接显示器")
    func disconnectIsUnavailableWhileLidIsClosed() async {
        // Given
        let context = makeContext()
        #expect(context.controller.isBuiltInDisplayActive)
        context.displayChanges.activeDisplayIDsToReturn = [3]

        // When
        context.displayChanges.trigger()
        await context.controller.enter(.disconnectExternal)

        // Then
        #expect(!context.controller.isBuiltInDisplayActive)
        #expect(context.externalDisplays.disableCalls.isEmpty)
        #expect(context.controller.state == .inactive)
        #expect(context.controller.presentedIssue == .nothingToReduce)
    }

    @Test("断开外接屏的值守不响应屏幕变化")
    func disconnectModeIgnoresDisplayChanges() async {
        // Given
        let context = makeContext()
        await context.controller.enter(.disconnectExternal)
        let eventCount = context.eventLog.events.count

        // When
        context.displayChanges.trigger()
        await context.controller.waitForPendingDisplayChange()

        // Then
        #expect(context.eventLog.events.count == eventCount)
        #expect(context.controller.state == .active)
    }

    @Test("断开外接屏的值守结束时不通知颜色变化")
    func disconnectExitDoesNotAnnounceColors() async {
        // Given
        let context = makeContext()
        await context.controller.enter(.disconnectExternal)

        // When
        await context.controller.exit()

        // Then
        #expect(!context.eventLog.events.contains("gamma.announce"))
    }
}
