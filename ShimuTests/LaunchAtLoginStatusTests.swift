import ServiceManagement
import Testing
@testable import Shimu

@Suite("登录启动状态")
struct LaunchAtLoginStatusTests {
    @Test("未注册映射为关闭")
    func mapsNotRegisteredToDisabled() {
        let status = LaunchAtLoginStatus(systemStatus: .notRegistered)

        #expect(status == .disabled)
    }

    @Test("已启用映射为生效")
    func mapsEnabledToEnabled() {
        let status = LaunchAtLoginStatus(systemStatus: .enabled)

        #expect(status == .enabled)
    }

    @Test("待批准映射为需要授权")
    func mapsRequiresApprovalToRequiresApproval() {
        let status = LaunchAtLoginStatus(systemStatus: .requiresApproval)

        #expect(status == .requiresApproval)
    }

    @Test("未找到服务映射为不可用")
    func mapsNotFoundToUnavailable() {
        let status = LaunchAtLoginStatus(systemStatus: .notFound)

        #expect(status == .unavailable)
    }
}
