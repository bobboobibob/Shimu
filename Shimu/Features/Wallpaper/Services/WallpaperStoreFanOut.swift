import Foundation

/// Rewrites WallpaperAgent's store so every Space shows the wallpaper that was just applied.
///
/// `NSWorkspace.setDesktopImageURL` only records the Space visible on each display. The store
/// (`~/Library/Application Support/com.apple.wallpaper/Store/Index.plist`) keeps one `Desktop` entry per
/// display, per Space and per Space-display pair. System Settings' "Show on all Spaces" writes the same
/// entry into every slot; this type does the same by copying the newest entry for the image.
/// The format is private, so anything unexpected is reported instead of guessed.
nonisolated enum WallpaperStoreFanOut {
    enum Outcome: Equatable, Sendable {
        case updated(storeData: Data, updatedEntries: Int)
        case alreadyApplied
        case wallpaperNotRecorded
        case unrecognizedFormat
    }

    static func fanOut(storeData: Data, imageURL: URL) -> Outcome {
        guard let root = try? PropertyListSerialization.propertyList(
                  from: storeData,
                  options: .mutableContainers,
                  format: nil
              ) as? NSMutableDictionary,
              let displays = root["Displays"] as? NSDictionary,
              let spaces = root["Spaces"] as? NSDictionary else {
            return .unrecognizedFormat
        }

        var slots: [NSMutableDictionary] = []
        func collectSlot(_ container: Any?) {
            guard let container = container as? NSMutableDictionary,
                  container["Desktop"] is NSDictionary else { return }
            slots.append(container)
        }
        collectSlot(root["AllSpacesAndDisplays"])
        displays.allValues.forEach(collectSlot)
        for case let space as NSDictionary in spaces.allValues {
            collectSlot(space["Default"])
            (space["Displays"] as? NSDictionary)?.allValues.forEach(collectSlot)
        }
        guard !slots.isEmpty else { return .unrecognizedFormat }

        let targetPath = canonicalPath(of: imageURL)
        let source = slots
            .compactMap { $0["Desktop"] as? NSDictionary }
            .filter { imagePath(of: $0) == targetPath }
            .max { lastSet(of: $0) < lastSet(of: $1) }
        guard let source, let sourceContent = source["Content"] else {
            return .wallpaperNotRecorded
        }
        let normalizedSourceContent = decodedPropertyList(sourceContent)

        var updatedEntries = 0
        for slot in slots {
            let content = (slot["Desktop"] as? NSDictionary)?["Content"]
            // LastSet/LastUse differ per slot even for the same choice, so only the content decides.
            // Nested property-list blobs are compared decoded because equal values can encode to different bytes.
            guard let content,
                  (decodedPropertyList(content) as AnyObject).isEqual(normalizedSourceContent) else {
                slot["Desktop"] = source.mutableCopy()
                updatedEntries += 1
                continue
            }
        }
        guard updatedEntries > 0 else { return .alreadyApplied }

        guard let data = try? PropertyListSerialization.data(
            fromPropertyList: root,
            format: .binary,
            options: 0
        ) else {
            return .unrecognizedFormat
        }
        return .updated(storeData: data, updatedEntries: updatedEntries)
    }

    static func imagePath(of desktopEntry: NSDictionary) -> String? {
        guard let content = desktopEntry["Content"] as? NSDictionary,
              let choice = (content["Choices"] as? NSArray)?.firstObject as? NSDictionary,
              let configuration = choice["Configuration"] as? Data,
              let decoded = try? PropertyListSerialization.propertyList(
                  from: configuration,
                  format: nil
              ) as? NSDictionary,
              let relative = (decoded["url"] as? NSDictionary)?["relative"] as? String,
              let url = URL(string: relative),
              url.isFileURL else {
            return nil
        }
        return canonicalPath(of: url)
    }

    /// Replaces every `Data` value that is itself a property list with its decoded form, recursively.
    private static func decodedPropertyList(_ value: Any) -> Any {
        switch value {
        case let data as Data:
            guard let decoded = try? PropertyListSerialization.propertyList(from: data, format: nil) else {
                return data
            }
            return decodedPropertyList(decoded)
        case let dictionary as NSDictionary:
            let result = NSMutableDictionary(capacity: dictionary.count)
            for (key, nested) in dictionary {
                result[key] = decodedPropertyList(nested)
            }
            return result
        case let array as NSArray:
            return array.map(decodedPropertyList) as NSArray
        default:
            return value
        }
    }

    private static func canonicalPath(of url: URL) -> String {
        url.standardizedFileURL.resolvingSymlinksInPath().path
    }

    private static func lastSet(of desktopEntry: NSDictionary) -> Date {
        desktopEntry["LastSet"] as? Date ?? .distantPast
    }
}
