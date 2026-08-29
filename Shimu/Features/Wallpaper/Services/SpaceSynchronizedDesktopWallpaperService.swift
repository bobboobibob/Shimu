import Foundation

@MainActor
final class SpaceSynchronizedDesktopWallpaperService: DesktopWallpaperApplying {
    private let wallpaper: any DesktopWallpaperApplying
    private let bookmarkStore: any ActiveWallpaperBookmarkStoring
    private let resourceAccess: any SecurityScopedResourceAccessing
    private let notificationCenter: NotificationCenter
    private let notificationName: Notification.Name
    private let isSynchronizationEnabled: @MainActor () -> Bool
    private let isReadableFile: @MainActor (URL) -> Bool

    private var observationToken: (any NSObjectProtocol)?
    private var observationContinuation: AsyncStream<Void>.Continuation?
    private var observationTask: Task<Void, Never>?
    private var operationTask: Task<Void, Never>?
    private var queuedApplications: [(
        url: URL,
        bookmark: Data,
        continuation: CheckedContinuation<DesktopWallpaperApplyResult, Never>
    )] = []
    private var isSpaceSynchronizationPending = false
    private var idleWaiters: [CheckedContinuation<Void, Never>] = []
    #if DEBUG
    private(set) var observationRegistrationCount = 0
    #endif

    init(
        wallpaper: any DesktopWallpaperApplying,
        bookmarkStore: any ActiveWallpaperBookmarkStoring,
        resourceAccess: any SecurityScopedResourceAccessing,
        notificationCenter: NotificationCenter,
        notificationName: Notification.Name,
        isSynchronizationEnabled: @escaping @MainActor () -> Bool,
        isReadableFile: @escaping @MainActor (URL) -> Bool = {
            FileManager.default.isReadableFile(atPath: $0.path)
        }
    ) {
        self.wallpaper = wallpaper
        self.bookmarkStore = bookmarkStore
        self.resourceAccess = resourceAccess
        self.notificationCenter = notificationCenter
        self.notificationName = notificationName
        self.isSynchronizationEnabled = isSynchronizationEnabled
        self.isReadableFile = isReadableFile
    }

    isolated deinit {
        observationTask?.cancel()
        observationContinuation?.finish()
        if let observationToken {
            notificationCenter.removeObserver(observationToken)
        }
        operationTask?.cancel()
    }

    func start() {
        guard observationTask == nil else { return }

        let (stream, continuation) = AsyncStream.makeStream(
            of: Void.self,
            bufferingPolicy: .bufferingNewest(1)
        )
        observationContinuation = continuation
        observationToken = notificationCenter.addObserver(
            forName: notificationName,
            object: nil,
            queue: nil
        ) { _ in
            continuation.yield()
        }
        #if DEBUG
        observationRegistrationCount += 1
        #endif
        observationTask = Task { @MainActor [weak self] in
            for await _ in stream {
                guard !Task.isCancelled else { return }
                self?.enqueueSpaceSynchronization()
            }
        }
    }

    func applyWallpaper(at imageURL: URL) async -> DesktopWallpaperApplyResult {
        let candidateBookmark: Data
        do {
            candidateBookmark = try bookmarkStore.createBookmark(for: imageURL)
        } catch {
            return .synchronizationPreparationFailed
        }

        return await withCheckedContinuation { continuation in
            queuedApplications.append((imageURL, candidateBookmark, continuation))
            startOperationIfNeeded()
        }
    }

    private func enqueueSpaceSynchronization() {
        guard isSynchronizationEnabled() else { return }
        isSpaceSynchronizationPending = true
        startOperationIfNeeded()
    }

    private func startOperationIfNeeded() {
        guard operationTask == nil else { return }
        operationTask = Task { @MainActor [weak self] in
            await self?.processQueuedOperations()
        }
    }

    private func processQueuedOperations() async {
        while !Task.isCancelled {
            if !queuedApplications.isEmpty {
                let operation = queuedApplications.removeFirst()
                let result = await wallpaper.applyWallpaper(at: operation.url)
                if result == .success {
                    bookmarkStore.save(operation.bookmark)
                }
                operation.continuation.resume(returning: result)
                continue
            }

            if isSpaceSynchronizationPending {
                isSpaceSynchronizationPending = false
                await synchronizeCurrentSpaceIfNeeded()
                continue
            }

            finishOperations()
            return
        }

        finishOperations()
    }

    private func synchronizeCurrentSpaceIfNeeded() async {
        guard isSynchronizationEnabled(), let bookmark = bookmarkStore.load() else { return }

        let resolved: ResolvedActiveWallpaperBookmark
        do {
            resolved = try bookmarkStore.resolveBookmark(bookmark)
        } catch {
            bookmarkStore.remove()
            return
        }

        let startedAccess = resourceAccess.startAccessing(resolved.url)
        guard startedAccess || isReadableFile(resolved.url) else { return }
        defer {
            if startedAccess {
                resourceAccess.stopAccessing(resolved.url)
            }
        }

        let result = await wallpaper.applyWallpaper(at: resolved.url)
        guard result == .success, resolved.isStale else { return }

        do {
            bookmarkStore.save(try bookmarkStore.createBookmark(for: resolved.url))
        } catch {
            // Keep the previous bookmark so a later Space change can retry.
        }
    }

    private func finishOperations() {
        operationTask = nil
        let waiters = idleWaiters
        idleWaiters.removeAll()
        waiters.forEach { $0.resume() }
    }

    #if DEBUG
    func synchronizeAfterSpaceChange() async {
        enqueueSpaceSynchronization()
        await waitUntilIdle()
    }

    func enqueueSpaceSynchronizationForTesting() {
        enqueueSpaceSynchronization()
    }

    func waitUntilIdle() async {
        guard operationTask != nil else { return }
        await withCheckedContinuation { continuation in
            idleWaiters.append(continuation)
        }
    }
    #endif
}
