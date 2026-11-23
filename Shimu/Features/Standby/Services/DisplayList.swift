import CoreGraphics

nonisolated enum DisplayList {
    static func online() -> [CGDirectDisplayID] {
        query(CGGetOnlineDisplayList)
    }

    static func active() -> [CGDirectDisplayID] {
        query(CGGetActiveDisplayList)
    }

    private static func query(
        _ list: (UInt32, UnsafeMutablePointer<CGDirectDisplayID>?, UnsafeMutablePointer<UInt32>?) -> CGError
    ) -> [CGDirectDisplayID] {
        var count: UInt32 = 0
        guard list(0, nil, &count) == .success, count > 0 else { return [] }
        var displayIDs = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard list(count, &displayIDs, &count) == .success else { return [] }
        return Array(displayIDs.prefix(Int(count)))
    }
}
