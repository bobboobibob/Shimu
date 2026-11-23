import Foundation
@testable import Shimu

/// Builds WallpaperAgent `Index.plist` data with the layout observed on macOS 27.2.
nonisolated enum WallpaperStoreFixture {
    static func desktopEntry(
        _ path: String,
        lastSet: Date = Date(timeIntervalSinceReferenceDate: 100),
        placement: String = "fill"
    ) -> [String: Any] {
        let configuration = try! PropertyListSerialization.data(
            fromPropertyList: [
                "type": "imageFile",
                "url": ["relative": URL(fileURLWithPath: path).absoluteString],
            ],
            format: .binary,
            options: 0
        )
        return [
            "Content": [
                "Choices": [[
                    "Configuration": configuration,
                    "Files": [Any](),
                    "Provider": "com.apple.wallpaper.choice.image",
                ]],
                "EncodedOptionValues": Data(placement.utf8),
                "Shuffle": "$null",
            ],
            "LastSet": lastSet,
            "LastUse": lastSet,
        ]
    }

    static var idleEntry: [String: Any] { [
        "Content": ["Choices": [["Configuration": Data(), "Files": [Any](), "Provider": "default"]]],
        "LastSet": Date(timeIntervalSinceReferenceDate: 1),
    ] }

    /// `spaces` maps a Space ID to its default entry and per-display entries; nil omits that `Desktop` key.
    static func store(
        displays: [String: [String: Any]?],
        spaces: [String: (defaultDesktop: [String: Any]?, displays: [String: [String: Any]?])]
    ) -> Data {
        func slot(_ desktop: [String: Any]?) -> [String: Any] {
            var slot: [String: Any] = ["Idle": idleEntry, "Type": "individual"]
            slot["Desktop"] = desktop
            return slot
        }
        var spaceRecords: [String: Any] = [:]
        for (spaceID, record) in spaces {
            spaceRecords[spaceID] = [
                "Default": slot(record.defaultDesktop),
                "Displays": record.displays.mapValues { slot($0) },
            ]
        }
        let root: [String: Any] = [
            "AllSpacesAndDisplays": ["Idle": idleEntry, "Type": "idle"],
            "Displays": displays.mapValues { slot($0) },
            "Spaces": spaceRecords,
        ]
        return try! PropertyListSerialization.data(fromPropertyList: root, format: .binary, options: 0)
    }

    /// Image path of every `Desktop` entry, keyed by a readable slot path.
    static func desktopPaths(in data: Data) -> [String: String?] {
        guard let root = try? PropertyListSerialization.propertyList(from: data, format: nil) as? NSDictionary else {
            return [:]
        }
        var result: [String: String?] = [:]
        for case let (id as String, display as NSDictionary) in root["Displays"] as? NSDictionary ?? [:] {
            if let desktop = display["Desktop"] as? NSDictionary {
                result["display/\(id)"] = WallpaperStoreFanOut.imagePath(of: desktop)
            }
        }
        for case let (id as String, space as NSDictionary) in root["Spaces"] as? NSDictionary ?? [:] {
            if let desktop = (space["Default"] as? NSDictionary)?["Desktop"] as? NSDictionary {
                result["space/\(id)/default"] = WallpaperStoreFanOut.imagePath(of: desktop)
            }
            for case let (displayID as String, slot as NSDictionary) in space["Displays"] as? NSDictionary ?? [:] {
                if let desktop = slot["Desktop"] as? NSDictionary {
                    result["space/\(id)/\(displayID)"] = WallpaperStoreFanOut.imagePath(of: desktop)
                }
            }
        }
        return result
    }

    static let oldPath = "/tmp/Wallpapers/old.jpg"
    static let newPath = "/tmp/Wallpapers/new.jpg"

    /// Two displays, three Spaces. The new image was recorded only for the Spaces visible on screen (S1, S2).
    static func afterPublicAPIWrite() -> Data {
        let old = desktopEntry(oldPath, lastSet: Date(timeIntervalSinceReferenceDate: 100))
        let new = desktopEntry(newPath, lastSet: Date(timeIntervalSinceReferenceDate: 200))
        return store(
            displays: ["D1": old, "D2": new],
            spaces: [
                "S1": (defaultDesktop: new, displays: ["D1": new]),
                "S2": (defaultDesktop: new, displays: ["D2": new]),
                "S3": (defaultDesktop: old, displays: ["D1": old]),
            ]
        )
    }
}
