import Testing
@testable import Shimu

@Suite("系统外观观察")
@MainActor
struct LiveSystemAppearanceObserverTests {
    @Test("重复启动只注册一次")
    func startsOnlyOnce() {
        // Given
        let observer = LiveSystemAppearanceObserver()

        // When
        observer.start { _ in }
        observer.start { _ in }

        // Then
        #expect(observer.observationRegistrationCount == 1)
    }

    @Test("停止后可以重新注册")
    func restartsAfterStopping() {
        // Given
        let observer = LiveSystemAppearanceObserver()
        observer.start { _ in }

        // When
        observer.stop()
        observer.start { _ in }

        // Then
        #expect(observer.observationRegistrationCount == 2)
    }

    @Test("未启动时可以重复停止")
    func stopsIdempotently() {
        // Given
        let observer = LiveSystemAppearanceObserver()

        // When
        observer.stop()
        observer.stop()

        // Then
        #expect(observer.observationRegistrationCount == 0)
    }

    @Test("观察进行中仍可释放对象")
    func releasesRunningObserver() {
        // Given
        weak var weakObserver: LiveSystemAppearanceObserver?

        // When
        do {
            let observer = LiveSystemAppearanceObserver()
            weakObserver = observer
            observer.start { _ in }
        }

        // Then
        #expect(weakObserver == nil)
    }
}
