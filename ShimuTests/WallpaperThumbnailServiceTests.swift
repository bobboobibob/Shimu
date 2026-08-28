import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import Shimu

@Suite("壁纸缩略图服务")
struct WallpaperThumbnailServiceTests {
    @Test("有效大图按目标像素降采样")
    func downsamplesImage() async throws {
        // Given
        let folderURL = try makeTemporaryDirectory(named: "downsample")
        defer { try? FileManager.default.removeItem(at: folderURL) }
        let imageURL = folderURL.appending(path: "large.png")
        try writePNG(to: imageURL, width: 800, height: 400)
        let item = WallpaperItem.fixture(url: imageURL)
        let service = WallpaperThumbnailService()

        // When
        let thumbnail = await service.thumbnail(for: item, maxPixelSize: 100)

        // Then
        let image = try #require(thumbnail)
        #expect(max(image.width, image.height) <= 100)
        #expect(image.width > image.height)
    }

    @Test("损坏图片返回失败而不是崩溃")
    func rejectsInvalidImage() async throws {
        // Given
        let folderURL = try makeTemporaryDirectory(named: "invalid")
        defer { try? FileManager.default.removeItem(at: folderURL) }
        let imageURL = folderURL.appending(path: "broken.jpg")
        try Data("not-an-image".utf8).write(to: imageURL)
        let service = WallpaperThumbnailService()

        // When
        let thumbnail = await service.thumbnail(
            for: .fixture(url: imageURL),
            maxPixelSize: 100
        )

        // Then
        #expect(thumbnail == nil)
    }

    @Test("缓存 key 随修改时间变化")
    func invalidatesCacheWhenModificationDateChanges() async throws {
        // Given
        let folderURL = try makeTemporaryDirectory(named: "cache")
        defer { try? FileManager.default.removeItem(at: folderURL) }
        let imageURL = folderURL.appending(path: "cached.png")
        try writePNG(to: imageURL, width: 200, height: 100)
        let firstItem = WallpaperItem.fixture(
            url: imageURL,
            modificationDate: Date(timeIntervalSinceReferenceDate: 10)
        )
        let secondItem = WallpaperItem.fixture(
            url: imageURL,
            modificationDate: Date(timeIntervalSinceReferenceDate: 20)
        )
        let service = WallpaperThumbnailService()

        // When
        _ = await service.thumbnail(for: firstItem, maxPixelSize: 100)
        _ = await service.thumbnail(for: firstItem, maxPixelSize: 100)
        let decodeCountAfterCacheHit = await service.decodeCount
        _ = await service.thumbnail(for: secondItem, maxPixelSize: 100)

        // Then
        #expect(decodeCountAfterCacheHit == 1)
        #expect(await service.decodeCount == 2)
    }

    private func makeTemporaryDirectory(named name: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appending(path: "Shimu-\(name)-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func writePNG(to url: URL, width: Int, height: Int) throws {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let context = try #require(
            CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        )
        context.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.8, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try #require(context.makeImage())
        let destination = try #require(
            CGImageDestinationCreateWithURL(
                url as CFURL,
                UTType.png.identifier as CFString,
                1,
                nil
            )
        )
        CGImageDestinationAddImage(destination, image, nil)
        #expect(CGImageDestinationFinalize(destination))
    }
}
