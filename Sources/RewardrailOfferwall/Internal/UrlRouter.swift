import Foundation

/// Where a link tapped inside the offerwall goes. Rewardrail's own pages stay in the web view; an offer's App Store
/// page, the advertiser's tracker and app links (itms-apps:, upi: …) open outside, in Safari or the App Store, so
/// attribution works as it does for any install. Script, file and data links are dropped.
enum UrlRouter {
    enum Route: Equatable { case wall, external, block }

    private static let blocked: Set<String> = ["javascript", "file", "data", "blob", "about"]

    static func route(_ url: URL?, wallHost: String) -> Route {
        guard let url, let scheme = url.scheme?.lowercased(), !scheme.isEmpty else { return .block }
        if blocked.contains(scheme) { return .block }
        if scheme != "http" && scheme != "https" { return .external }   // itms-apps:, mailto:, tel:, upi:
        guard let host = url.host?.lowercased(), !host.isEmpty else { return .block }
        return host == wallHost.lowercased() ? .wall : .external
    }
}
