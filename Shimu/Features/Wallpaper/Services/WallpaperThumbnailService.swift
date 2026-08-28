import CoreGraphics
import Foundation
import ImageIO

actor WallpaperThumbnailService {
    private let cache = NSCache<NSString, CGImage>()

    #if DEBUG
    private(set) var decodeCount = 0

    var cacheCountLimit: Int { cache.countLimit }
    var cacheCostLimit: Int { cache.totalCostLimit }
    #endif

    init() {
        cache.countLimit = 160
        cache.totalCostLimit = 100_663_296
    }

    func thumbnail(for item: WallpaperItem, maxPixelSize: Int) -> CGImage? {
        guard maxPixelSize > 0, !Task.isCancelled else { return nil }
        let key = "\(item.thumbnailCacheKey)|\(maxPixelSize)" as NSString
        if let cachedImage = cache.object(forKey: key) {
            return cachedImage
        }

        #if DEBUG
        decodeCount += 1
        #endif

        let sourceOptions: [CFString: Any] = [
            kCGImageSourceShouldCache: false,
        ]
        guard let source = CGImageSourceCreateWithURL(
            item.url as CFURL,
            sourceOptions as CFDictionary
        ) else {
            return nil
        }

        let thumbnailOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        guard !Task.isCancelled,
              let image = CGImageSourceCreateThumbnailAtIndex(
                  source,
                  0,
                  thumbnailOptions as CFDictionary
              )
        else {
            return nil
        }

        cache.setObject(image, forKey: key, cost: image.bytesPerRow * image.height)
        return image
    }
}
