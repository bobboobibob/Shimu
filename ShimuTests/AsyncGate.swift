actor AsyncGate {
    private var isOpen = false
    private var isOccupied = false
    private var waiter: CheckedContinuation<Void, Never>?
    private var occupancyObservers: [CheckedContinuation<Void, Never>] = []

    func wait() async {
        guard !isOpen else { return }
        isOccupied = true
        occupancyObservers.forEach { $0.resume() }
        occupancyObservers.removeAll()
        await withCheckedContinuation { continuation in
            waiter = continuation
        }
    }

    func waitUntilOccupied() async {
        guard !isOccupied else { return }
        await withCheckedContinuation { continuation in
            occupancyObservers.append(continuation)
        }
    }

    func open() {
        isOpen = true
        waiter?.resume()
        waiter = nil
    }
}
