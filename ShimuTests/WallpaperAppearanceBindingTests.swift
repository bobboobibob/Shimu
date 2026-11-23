import Testing
@testable import Shimu

@Suite("壁纸外观归属规则")
struct WallpaperAppearanceBindingTests {
    private let ordered = ["a.jpg", "b.jpg", "c.jpg"]

    @Test("当前壁纸已归属目标外观时保持不变")
    func keepsCurrentAssignedWallpaper() {
        // Given
        let binding = WallpaperAppearanceBinding.fixture(
            darkFileNames: ["a.jpg", "b.jpg"],
            lastUsedDarkFileName: "a.jpg"
        )

        // When
        let fileName = binding.preferredFileName(for: .dark, currentFileName: "b.jpg", orderedFileNames: ordered)

        // Then
        #expect(fileName == "b.jpg")
    }

    @Test("优先使用该外观上次使用的壁纸")
    func prefersLastUsedWallpaper() {
        // Given
        let binding = WallpaperAppearanceBinding.fixture(
            darkFileNames: ["a.jpg", "b.jpg"],
            lastUsedDarkFileName: "b.jpg"
        )

        // When
        let fileName = binding.preferredFileName(for: .dark, currentFileName: "c.jpg", orderedFileNames: ordered)

        // Then
        #expect(fileName == "b.jpg")
    }

    @Test("上次使用的壁纸不在图库时按图库顺序取第一张")
    func fallsBackToLibraryOrder() {
        // Given
        let binding = WallpaperAppearanceBinding.fixture(
            darkFileNames: ["c.jpg", "b.jpg", "gone.jpg"],
            lastUsedDarkFileName: "gone.jpg"
        )

        // When
        let fileName = binding.preferredFileName(for: .dark, currentFileName: nil, orderedFileNames: ordered)

        // Then
        #expect(fileName == "b.jpg")
    }

    @Test("没有可用候选时不选择")
    func returnsNilWithoutCandidates() {
        // Given
        let binding = WallpaperAppearanceBinding.fixture(darkFileNames: ["gone.jpg"])

        // When
        let fileName = binding.preferredFileName(for: .dark, currentFileName: "a.jpg", orderedFileNames: ordered)

        // Then
        #expect(fileName == nil)
    }

    @Test("移出外观时一并清除该外观的上次使用记录")
    func clearsLastUsedOnRemoval() {
        // Given
        var binding = WallpaperAppearanceBinding.fixture(
            darkFileNames: ["a.jpg", "b.jpg"],
            lastUsedDarkFileName: "a.jpg"
        )

        // When
        binding.setFileName("a.jpg", isAssigned: false, for: .dark)

        // Then
        #expect(binding == .fixture(darkFileNames: ["b.jpg"]))
    }

    @Test("记录使用只影响该壁纸所属的外观")
    func recordsUsageOnlyForAssignedModes() {
        // Given
        var binding = WallpaperAppearanceBinding.fixture(
            lightFileNames: ["a.jpg"],
            darkFileNames: ["b.jpg"],
            lastUsedLightFileName: "a.jpg"
        )

        // When
        binding.recordUsage(of: "b.jpg")
        binding.recordUsage(of: "c.jpg")

        // Then
        #expect(binding.lastUsedFileName(for: .light) == "a.jpg")
        #expect(binding.lastUsedFileName(for: .dark) == "b.jpg")
    }

    @Test("同一张壁纸可同时归属两种外观")
    func allowsBothModes() {
        // Given
        var binding = WallpaperAppearanceBinding.empty

        // When
        binding.setFileName("a.jpg", isAssigned: true, for: .light)
        binding.setFileName("a.jpg", isAssigned: true, for: .dark)

        // Then
        #expect(binding.modes(boundTo: "a.jpg") == [.light, .dark])
    }

    @Test("初始化丢弃空文件名和不属于集合的上次使用记录")
    func normalizesOnInit() {
        // Given / When
        let binding = WallpaperAppearanceBinding.fixture(
            lightFileNames: ["", "a.jpg"],
            lastUsedLightFileName: "b.jpg"
        )

        // Then
        #expect(binding.fileNames(for: .light) == ["a.jpg"])
        #expect(binding.lastUsedFileName(for: .light) == nil)
    }
}
