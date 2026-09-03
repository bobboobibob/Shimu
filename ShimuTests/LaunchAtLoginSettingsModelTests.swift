import Foundation
import Testing
@testable import Shimu

@Suite("登录启动设置状态")
struct LaunchAtLoginSettingsModelTests {
    @Test("初始化读取关闭状态")
    func initializesWithDisabledStatus() {
        let service = LaunchAtLoginServicingSpyingStub()
        service.statusToReturn = .disabled

        let model = LaunchAtLoginSettingsModel(service: service)

        #expect(model.status == .disabled)
        #expect(!model.isRequestedEnabled)
        #expect(!model.isEffectivelyEnabled)
    }

    @Test("初始化读取生效状态")
    func initializesWithEnabledStatus() {
        let service = LaunchAtLoginServicingSpyingStub()
        service.statusToReturn = .enabled

        let model = LaunchAtLoginSettingsModel(service: service)

        #expect(model.status == .enabled)
        #expect(model.isRequestedEnabled)
        #expect(model.isEffectivelyEnabled)
    }

    @Test("初始化读取待批准状态")
    func initializesWithRequiresApprovalStatus() {
        let service = LaunchAtLoginServicingSpyingStub()
        service.statusToReturn = .requiresApproval

        let model = LaunchAtLoginSettingsModel(service: service)

        #expect(model.status == .requiresApproval)
        #expect(model.isRequestedEnabled)
        #expect(!model.isEffectivelyEnabled)
        #expect(model.requiresApproval)
    }

    @Test("初始化读取不可用状态")
    func initializesWithUnavailableStatus() {
        let service = LaunchAtLoginServicingSpyingStub()
        service.statusToReturn = .unavailable

        let model = LaunchAtLoginSettingsModel(service: service)

        #expect(model.status == .unavailable)
        #expect(!model.isRequestedEnabled)
        #expect(model.isUnavailable)
    }

    @Test("启用后回读系统生效状态")
    func enablesAndRefreshesStatus() {
        let service = LaunchAtLoginServicingSpyingStub()
        service.statusAfterEnabling = .enabled
        let model = LaunchAtLoginSettingsModel(service: service)

        model.setRequestedEnabled(true)

        #expect(service.enableCallCount == 1)
        #expect(service.disableCallCount == 0)
        #expect(model.status == .enabled)
        #expect(model.presentedError == nil)
    }

    @Test("停用后回读系统关闭状态")
    func disablesAndRefreshesStatus() {
        let service = LaunchAtLoginServicingSpyingStub()
        service.statusToReturn = .enabled
        service.statusAfterDisabling = .disabled
        let model = LaunchAtLoginSettingsModel(service: service)

        model.setRequestedEnabled(false)

        #expect(service.enableCallCount == 0)
        #expect(service.disableCallCount == 1)
        #expect(model.status == .disabled)
        #expect(model.presentedError == nil)
    }

    @Test("待批准状态不会重复注册")
    func doesNotEnableAgainWhenApprovalIsRequired() {
        let service = LaunchAtLoginServicingSpyingStub()
        service.statusToReturn = .requiresApproval
        let model = LaunchAtLoginSettingsModel(service: service)

        model.setRequestedEnabled(true)

        #expect(service.enableCallCount == 0)
        #expect(model.status == .requiresApproval)
        #expect(model.isRequestedEnabled)
        #expect(!model.isEffectivelyEnabled)
    }

    @Test("操作前回读外部状态避免重复注册")
    func refreshesBeforeChangingRegistration() {
        let service = LaunchAtLoginServicingSpyingStub()
        let model = LaunchAtLoginSettingsModel(service: service)
        service.statusToReturn = .enabled

        model.setRequestedEnabled(true)

        #expect(service.enableCallCount == 0)
        #expect(model.status == .enabled)
        #expect(model.presentedError == nil)
    }

    @Test("启用失败后回读状态并显示稳定错误")
    func refreshesStatusAfterEnableFailure() {
        let service = LaunchAtLoginServicingSpyingStub()
        service.statusToReturn = .disabled
        service.enableErrorToThrow = CocoaError(.fileWriteUnknown)
        let model = LaunchAtLoginSettingsModel(service: service)

        model.setRequestedEnabled(true)

        #expect(service.enableCallCount == 1)
        #expect(model.status == .disabled)
        #expect(model.presentedError == .enableFailed)
    }

    @Test("停用失败后回读状态并显示稳定错误")
    func refreshesStatusAfterDisableFailure() {
        let service = LaunchAtLoginServicingSpyingStub()
        service.statusToReturn = .enabled
        service.disableErrorToThrow = CocoaError(.fileWriteUnknown)
        let model = LaunchAtLoginSettingsModel(service: service)

        model.setRequestedEnabled(false)

        #expect(service.disableCallCount == 1)
        #expect(model.status == .enabled)
        #expect(model.presentedError == .disableFailed)
    }

    @Test("刷新会读取外部改变后的状态")
    func refreshesExternallyChangedStatus() {
        let service = LaunchAtLoginServicingSpyingStub()
        let model = LaunchAtLoginSettingsModel(service: service)
        service.statusToReturn = .enabled

        model.refresh()

        #expect(model.status == .enabled)
    }

    @Test("打开系统设置只转发一次")
    func opensSystemSettingsOnce() {
        let service = LaunchAtLoginServicingSpyingStub()
        let model = LaunchAtLoginSettingsModel(service: service)

        model.openSystemLoginItemsSettings()

        #expect(service.openSystemSettingsCallCount == 1)
    }

    @Test("关闭错误会清除当前提示")
    func dismissesPresentedError() {
        let service = LaunchAtLoginServicingSpyingStub()
        service.enableErrorToThrow = CocoaError(.fileWriteUnknown)
        let model = LaunchAtLoginSettingsModel(service: service)
        model.setRequestedEnabled(true)

        model.dismissError()

        #expect(!model.isPresentingError)
        #expect(model.presentedError == nil)
    }
}
