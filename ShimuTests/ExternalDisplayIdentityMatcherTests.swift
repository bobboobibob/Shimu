import CoreGraphics
import Testing
@testable import Shimu

@Suite("唤醒后识别外接显示器")
struct ExternalDisplayIdentityMatcherTests {
    private func screen(_ id: UInt32, _ serial: UInt32) -> ExternalDisplayIdentity {
        .init(displayID: id, vendorNumber: 1, modelNumber: 2, serialNumber: serial)
    }

    @Test("序列号优先，唯一型号次之，身份冲突与不确定的候选均跳过", arguments: [
        ([1, 2], [2, 1], [1: 12, 2: 11]), ([4], [4], [1: 11]),
        ([0], [8], [1: 11]), ([0], [8, 9], [:]), ([4], [5], [:]),
        ([0, 0], [8], [:])
    ] as [([UInt32], [UInt32], [UInt32: UInt32])])
    func matchesHardware(saved: [UInt32], online: [UInt32], expected: [UInt32: UInt32]) {
        // Given
        let recorded = saved.enumerated().map { screen(UInt32($0.offset + 1), $0.element) }
        let candidates = online.enumerated().map { screen(UInt32($0.offset + 11), $0.element) }

        // When
        let result = ExternalDisplayIdentityMatcher.fallbackDisplayIDs(
            forUnrestoredIDs: recorded.map(\.displayID), recordedIdentities: recorded, inactiveOnlineExternals: candidates
        )

        // Then
        #expect(result == expected)
    }

    @Test("相同显示器 ID 若已分配给另一台硬件则拒绝直接启用")
    func rejectsReusedID() {
        // Given
        let saved = screen(3, 12)

        // When
        let different = saved.conflicts(with: screen(3, 13))
        let unreported = saved.conflicts(with: screen(3, 0))

        // Then
        #expect(different)
        #expect(!unreported)
    }

    @Test("旧快照仅在单一候选时恢复", arguments: [1, 2])
    func legacy(candidateCount: Int) {
        // Given
        let candidates = (1...candidateCount).map { screen(UInt32($0), 0) }

        // When
        let result = ExternalDisplayIdentityMatcher.fallbackDisplayIDs(
            forUnrestoredIDs: [7], recordedIdentities: [], inactiveOnlineExternals: candidates
        )

        // Then
        #expect(result == (candidateCount == 1 ? [7: 1] : [:]))
    }
}
