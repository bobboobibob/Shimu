import Foundation

/// Recognizes one key pressed several times in quick succession, such as Esc three times.
/// Auto-repeat from holding the key does not count, and any other key starts the count over.
nonisolated struct RepeatedKeyPressDetector: Sendable {
    let keyCode: Int64
    let requiredPresses: Int
    /// Longest gap allowed between two consecutive presses, in nanoseconds.
    let maximumInterval: UInt64

    private var pressCount = 0
    private var lastPressTimestamp: UInt64?

    init(keyCode: Int64, requiredPresses: Int = 3, maximumIntervalMilliseconds: UInt64 = 750) {
        self.keyCode = keyCode
        self.requiredPresses = requiredPresses
        self.maximumInterval = maximumIntervalMilliseconds * 1_000_000
    }

    /// Returns true when this key-down completes the sequence. `timestamp` is in nanoseconds.
    mutating func registerKeyDown(keyCode: Int64, isAutorepeat: Bool, timestamp: UInt64) -> Bool {
        guard keyCode == self.keyCode else {
            reset()
            return false
        }
        guard !isAutorepeat else { return false }

        if let lastPressTimestamp,
           timestamp >= lastPressTimestamp,
           timestamp - lastPressTimestamp <= maximumInterval {
            pressCount += 1
        } else {
            pressCount = 1
        }
        lastPressTimestamp = timestamp

        guard pressCount >= requiredPresses else { return false }
        reset()
        return true
    }

    mutating func reset() {
        pressCount = 0
        lastPressTimestamp = nil
    }
}
