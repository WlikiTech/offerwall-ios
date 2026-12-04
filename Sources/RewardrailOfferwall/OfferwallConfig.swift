import UIKit

/// How the offerwall opens in this app.
///
/// ```swift
/// var config = OfferwallConfig(placementKey: "pk_live_…")
/// config.loaderBackgroundColor = UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1)
/// config.loaderLogo = UIImage(named: "Logo")
/// try Rewardrail.initialize(config)
/// ```
public struct OfferwallConfig {
    /// The app's placement key from the Rewardrail panel (Apps & pages › the app › Keys).
    public let placementKey: String

    /// Rewardrail's server. Leave it; set only for a test server, e.g. "http://127.0.0.1:8200" for a local one.
    public var endpoint: String

    /// Hide the status bar while the offerwall is open.
    public var fullscreen = false

    /// The colour behind the loading spinner (the app's brand colour). Default: the system background.
    public var loaderBackgroundColor: UIColor?

    /// The app's logo above the loading spinner.
    public var loaderLogo: UIImage?

    public init(placementKey: String, endpoint: String = Rewardrail.defaultEndpoint) {
        self.placementKey = placementKey.trimmingCharacters(in: .whitespacesAndNewlines)
        var e = endpoint.trimmingCharacters(in: .whitespacesAndNewlines)
        while e.hasSuffix("/") { e.removeLast() }
        self.endpoint = e
    }

    /// Why this config cannot be used, in words, or nil.
    var problem: String? {
        if placementKey.isEmpty { return "The placement key is empty. Copy it from the Rewardrail panel." }
        if !(endpoint.hasPrefix("https://") || Checks.isLocalEndpoint(endpoint)) { return "The endpoint must use https." }
        return nil
    }
}
