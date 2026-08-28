import Foundation

#if DEBUG
@MainActor
final class SecurityScopedResourceAccessingSpyingStub: SecurityScopedResourceAccessing {
    var startResultToReturn = true
    private(set) var startedURLs: [URL] = []
    private(set) var stoppedURLs: [URL] = []

    func startAccessing(_ url: URL) -> Bool {
        startedURLs.append(url)
        return startResultToReturn
    }

    func stopAccessing(_ url: URL) {
        stoppedURLs.append(url)
    }
}
#endif
