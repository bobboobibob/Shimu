import AppKit
import Testing
@testable import Shimu

@Suite("值守系统通知监听")
@MainActor
struct LiveStandbySessionMonitorTests {
    private let workspace = NotificationCenter()
    private let distributed = NotificationCenter()

    private func monitor() -> LiveStandbySessionMonitor {
        .init(workspaceNotificationCenter: workspace, distributedNotificationCenter: distributed)
    }

    private func postEvents() {
        workspace.post(name: NSWorkspace.willSleepNotification, object: nil)
        workspace.post(name: NSWorkspace.didWakeNotification, object: nil)
        distributed.post(name: LiveStandbySessionMonitor.screenLockedNotification, object: nil)
        distributed.post(name: LiveStandbySessionMonitor.screenUnlockedNotification, object: nil)
    }

    @Test("按顺序转发睡眠、唤醒、锁屏与解锁通知")
    func forwardsEvents() {
        // Given
        let service = monitor()
        var events: [StandbySessionEvent] = []
        service.start { events.append($0) }

        // When
        postEvents()

        // Then
        #expect(events == [.willSleep, .didWake, .screenDidLock, .screenDidUnlock])
        withExtendedLifetime(service) {}
    }

    @Test("重复开始监听只转发一次")
    func restarts() {
        // Given
        let service = monitor()
        var count = 0
        service.start { _ in count += 1 }

        // When
        service.start { _ in count += 1 }
        postEvents()

        // Then
        #expect(count == 4)
        withExtendedLifetime(service) {}
    }

    @Test("停止监听后不再转发")
    func stops() {
        // Given
        let service = monitor()
        var count = 0
        service.start { _ in count += 1 }

        // When
        service.stop()
        postEvents()

        // Then
        #expect(count == 0)
    }

    @Test("释放监听对象会注销两个通知中心的观察者")
    func releases() {
        // Given
        var count = 0
        do {
            let service = monitor()
            service.start { _ in count += 1 }
        }

        // When
        postEvents()

        // Then
        #expect(count == 0)
    }
}
