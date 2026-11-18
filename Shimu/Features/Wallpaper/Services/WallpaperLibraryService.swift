import Foundation

@MainActor
final class WallpaperLibraryService: WallpaperLibraryLoading {
    private let bookmarkStore: any WallpaperFolderBookmarkStoring
    private let bookmarkClient: any WallpaperFolderBookmarking
    private let resourceAccess: any SecurityScopedResourceAccessing
    private let enumerator: any WallpaperFileEnumerating
    private let orderStore: any WallpaperOrderStoring
    private let bindingStore: any WallpaperAppearanceBindingStoring

    private var activeFolderURL: URL?
    private var activeItemIDs: Set<WallpaperItem.ID> = []
    private var loadTask: Task<WallpaperLibraryState, Never>?
    private var requestID = 0

    init(
        bookmarkStore: any WallpaperFolderBookmarkStoring,
        bookmarkClient: any WallpaperFolderBookmarking,
        resourceAccess: any SecurityScopedResourceAccessing,
        enumerator: any WallpaperFileEnumerating,
        orderStore: any WallpaperOrderStoring,
        bindingStore: any WallpaperAppearanceBindingStoring = WallpaperAppearanceBindingStore()
    ) {
        self.bookmarkStore = bookmarkStore
        self.bookmarkClient = bookmarkClient
        self.resourceAccess = resourceAccess
        self.enumerator = enumerator
        self.orderStore = orderStore
        self.bindingStore = bindingStore
    }

    func restoreFolder() async -> WallpaperLibraryState {
        let currentRequestID = beginRequest()
        let task = Task { [weak self] in
            guard let self else { return WallpaperLibraryState.failed(.serviceUnavailable) }
            return await self.performRestore(requestID: currentRequestID)
        }
        loadTask = task
        let state = await task.value
        finishRequest(currentRequestID)
        return state
    }

    func selectFolder(at url: URL) async -> WallpaperLibraryState {
        let currentRequestID = beginRequest()
        let task = Task { [weak self] in
            guard let self else { return WallpaperLibraryState.failed(.serviceUnavailable) }
            return await self.performSelection(url, requestID: currentRequestID)
        }
        loadTask = task
        let state = await task.value
        finishRequest(currentRequestID)
        return state
    }

    func persistOrder(_ items: [WallpaperItem]) {
        guard let activeFolderURL,
              !items.isEmpty,
              items.count == activeItemIDs.count,
              Set(items.map(\.id)) == activeItemIDs,
              items.allSatisfy({
                  $0.url.deletingLastPathComponent().standardizedFileURL
                      == activeFolderURL.standardizedFileURL
              })
        else {
            return
        }

        orderStore.saveOrder(items.map(\.displayName), for: activeFolderURL)
    }

    func loadAppearanceBinding() -> WallpaperAppearanceBinding {
        guard let activeFolderURL else { return .empty }
        return bindingStore.loadBinding(for: activeFolderURL)
    }

    func persistAppearanceBinding(_ binding: WallpaperAppearanceBinding) {
        guard let activeFolderURL else { return }
        bindingStore.saveBinding(binding, for: activeFolderURL)
    }

    isolated deinit {
        loadTask?.cancel()
        stopActiveAccess()
    }

    private func beginRequest() -> Int {
        loadTask?.cancel()
        requestID += 1
        return requestID
    }

    private func finishRequest(_ finishedRequestID: Int) {
        if finishedRequestID == requestID {
            loadTask = nil
        }
    }

    private func performRestore(requestID: Int) async -> WallpaperLibraryState {
        guard let bookmarkData = bookmarkStore.load() else {
            stopActiveAccess()
            return .noFolder
        }

        let resolved: ResolvedWallpaperFolderBookmark
        do {
            resolved = try bookmarkClient.resolveBookmark(bookmarkData)
        } catch {
            stopActiveAccess()
            return .permissionLost(folderName: nil)
        }

        return await activate(
            folderURL: resolved.url,
            shouldRefreshBookmark: resolved.isStale,
            requestID: requestID
        )
    }

    private func performSelection(_ url: URL, requestID: Int) async -> WallpaperLibraryState {
        await activate(folderURL: url, shouldRefreshBookmark: true, requestID: requestID)
    }

    private func activate(
        folderURL: URL,
        shouldRefreshBookmark: Bool,
        requestID: Int
    ) async -> WallpaperLibraryState {
        guard !Task.isCancelled, requestID == self.requestID else { return .loading }

        stopActiveAccess()
        guard resourceAccess.startAccessing(folderURL) else {
            return .permissionLost(folderName: folderURL.lastPathComponent)
        }
        activeFolderURL = folderURL

        if shouldRefreshBookmark {
            do {
                bookmarkStore.save(try bookmarkClient.createBookmark(for: folderURL))
            } catch {
                stopActiveAccess()
                return .failed(.bookmarkCreationFailed)
            }
        }

        do {
            let items = try await enumerator.items(in: folderURL)
            try Task.checkCancellation()
            guard requestID == self.requestID else { return .loading }
            let folderName = folderURL.lastPathComponent
            activeItemIDs = Set(items.map(\.id))
            let orderedItems = orderedItems(items, in: folderURL)
            return orderedItems.isEmpty
                ? .empty(folderName: folderName)
                : .loaded(folderName: folderName, items: orderedItems)
        } catch is CancellationError {
            return .loading
        } catch {
            if requestID == self.requestID {
                return .failed(.enumerationFailed)
            }
            return .loading
        }
    }

    private func stopActiveAccess() {
        guard let activeFolderURL else { return }
        resourceAccess.stopAccessing(activeFolderURL)
        self.activeFolderURL = nil
        activeItemIDs = []
    }

    private func orderedItems(
        _ items: [WallpaperItem],
        in folderURL: URL
    ) -> [WallpaperItem] {
        guard let savedOrder = orderStore.loadOrder(for: folderURL) else {
            return items
        }

        let itemsByName = Dictionary(uniqueKeysWithValues: items.map { ($0.displayName, $0) })
        var includedNames: Set<String> = []
        var result: [WallpaperItem] = []
        result.reserveCapacity(items.count)

        for fileName in savedOrder {
            guard includedNames.insert(fileName).inserted,
                  let item = itemsByName[fileName]
            else {
                continue
            }
            result.append(item)
        }

        for item in items where includedNames.insert(item.displayName).inserted {
            result.append(item)
        }

        let normalizedOrder = result.map(\.displayName)
        if normalizedOrder != savedOrder {
            orderStore.saveOrder(normalizedOrder, for: folderURL)
        }
        return result
    }
}
