import Foundation
import Testing
@testable import Shimu

@Suite("桌面场景验证")
struct DesktopSceneValidationTests {
    @Test("场景名称去除首尾空白后必须为 1 到 40 个字符", arguments: [
        ("   ", false),
        ("工", true),
        (String(repeating: "夜", count: 40), true),
        (String(repeating: "夜", count: 41), false),
    ])
    func validatesName(name: String, expectedIsValid: Bool) {
        // Given
        let draft = DesktopSceneDraft.fixture(name: name)

        // Then
        #expect(draft.isValid == expectedIsValid)
    }

    @Test("保存名称使用去除首尾空白后的值")
    func normalizesName() {
        // Given
        let draft = DesktopSceneDraft.fixture(name: "  夜晚  ")

        // Then
        #expect(draft.normalizedName == "夜晚")
    }

    @Test("场景按最近使用、创建时间和 UUID 稳定排序")
    func sortsScenesDeterministically() {
        // Given
        let old = Date(timeIntervalSinceReferenceDate: 10)
        let new = Date(timeIntervalSinceReferenceDate: 20)
        let scenes = [
            DesktopScene.fixture(
                id: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3)),
                name: "未使用-新",
                createdAt: new
            ),
            DesktopScene.fixture(
                id: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2)),
                name: "最近使用",
                createdAt: old,
                lastUsedAt: new
            ),
            DesktopScene.fixture(
                id: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1)),
                name: "未使用-旧",
                createdAt: old
            ),
        ]

        // When
        let sorted = DesktopScene.sortedForDisplay(scenes)

        // Then
        #expect(sorted.map(\.name) == ["最近使用", "未使用-新", "未使用-旧"])
    }
}
