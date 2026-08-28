import Foundation

@MainActor
protocol SecurityScopedResourceAccessing: AnyObject {
    func startAccessing(_ url: URL) -> Bool
    func stopAccessing(_ url: URL)
}
