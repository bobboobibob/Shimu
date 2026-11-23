import Testing
@testable import Shimu

@Suite("连按按键识别")
struct RepeatedKeyPressDetectorTests {
    private let escape: Int64 = 53
    private let otherKey: Int64 = 0
    private let millisecond: UInt64 = 1_000_000

    private func makeDetector() -> RepeatedKeyPressDetector {
        RepeatedKeyPressDetector(keyCode: escape, requiredPresses: 3, maximumIntervalMilliseconds: 750)
    }

    @Test("快速按三下触发")
    func triggersOnThreeQuickPresses() {
        // Given
        var detector = makeDetector()

        // When
        let first = detector.registerKeyDown(keyCode: escape, isAutorepeat: false, timestamp: 0)
        let second = detector.registerKeyDown(keyCode: escape, isAutorepeat: false, timestamp: 300 * millisecond)
        let third = detector.registerKeyDown(keyCode: escape, isAutorepeat: false, timestamp: 600 * millisecond)

        // Then
        #expect(!first)
        #expect(!second)
        #expect(third)
    }

    @Test("两次之间隔太久就重新计数")
    func restartsAfterLongGap() {
        // Given
        var detector = makeDetector()
        _ = detector.registerKeyDown(keyCode: escape, isAutorepeat: false, timestamp: 0)
        _ = detector.registerKeyDown(keyCode: escape, isAutorepeat: false, timestamp: 300 * millisecond)

        // When
        let afterGap = detector.registerKeyDown(keyCode: escape, isAutorepeat: false, timestamp: 1_200 * millisecond)
        let next = detector.registerKeyDown(keyCode: escape, isAutorepeat: false, timestamp: 1_400 * millisecond)
        let last = detector.registerKeyDown(keyCode: escape, isAutorepeat: false, timestamp: 1_600 * millisecond)

        // Then
        #expect(!afterGap)
        #expect(!next)
        #expect(last)
    }

    @Test("中间按了别的键就重新计数")
    func otherKeyResetsCount() {
        // Given
        var detector = makeDetector()
        _ = detector.registerKeyDown(keyCode: escape, isAutorepeat: false, timestamp: 0)
        _ = detector.registerKeyDown(keyCode: escape, isAutorepeat: false, timestamp: 200 * millisecond)

        // When
        _ = detector.registerKeyDown(keyCode: otherKey, isAutorepeat: false, timestamp: 300 * millisecond)
        let afterOtherKey = detector.registerKeyDown(keyCode: escape, isAutorepeat: false, timestamp: 400 * millisecond)

        // Then
        #expect(!afterOtherKey)
    }

    @Test("按住不放的连发不计数")
    func ignoresAutorepeat() {
        // Given
        var detector = makeDetector()
        _ = detector.registerKeyDown(keyCode: escape, isAutorepeat: false, timestamp: 0)

        // When
        let firstRepeat = detector.registerKeyDown(keyCode: escape, isAutorepeat: true, timestamp: 100 * millisecond)
        let secondRepeat = detector.registerKeyDown(keyCode: escape, isAutorepeat: true, timestamp: 200 * millisecond)

        // Then
        #expect(!firstRepeat)
        #expect(!secondRepeat)
    }

    @Test("触发后要再按三下才会再次触发")
    func requiresFullSequenceAfterTrigger() {
        // Given
        var detector = makeDetector()
        for index in 0..<3 {
            _ = detector.registerKeyDown(keyCode: escape, isAutorepeat: false, timestamp: UInt64(index) * 100 * millisecond)
        }

        // When
        let fourth = detector.registerKeyDown(keyCode: escape, isAutorepeat: false, timestamp: 400 * millisecond)
        let fifth = detector.registerKeyDown(keyCode: escape, isAutorepeat: false, timestamp: 500 * millisecond)

        // Then
        #expect(!fourth)
        #expect(!fifth)
    }

    @Test("时间倒退时从头计数")
    func restartsWhenTimestampGoesBackwards() {
        // Given
        var detector = makeDetector()
        _ = detector.registerKeyDown(keyCode: escape, isAutorepeat: false, timestamp: 1_000 * millisecond)
        _ = detector.registerKeyDown(keyCode: escape, isAutorepeat: false, timestamp: 1_100 * millisecond)

        // When
        let backwards = detector.registerKeyDown(keyCode: escape, isAutorepeat: false, timestamp: 500 * millisecond)

        // Then
        #expect(!backwards)
    }
}
