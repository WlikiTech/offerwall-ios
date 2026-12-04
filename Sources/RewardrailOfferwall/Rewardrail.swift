import UIKit

/// Rewardrail Offerwall for iOS.
///
/// ```swift
/// // once, at launch (application(_:didFinishLaunchingWithOptions:) or your App's init)
/// try Rewardrail.initialize(OfferwallConfig(placementKey: "pk_live_…"))
///
/// // when the user taps "Earn coins": a user link signed by YOUR server, then open
/// Rewardrail.setUser(try UserLink(userId: id, timestamp: ts, signature: sig))
/// Rewardrail.showOfferwall(from: viewController, delegate: self)
/// ```
/// Rewards reach your server through the app's reward callback (set in the Rewardrail panel), never through the app.
/// Call everything from the main thread.
public enum Rewardrail {
    /// The SDK's version, sent to Rewardrail with each session.
    public static let version = "0.1.0"

    /// Rewardrail's server when the config sets none (production). A local server goes in the config's endpoint.
    public static let defaultEndpoint = "https://offer.trackopia.in"

    static private(set) var config: OfferwallConfig?
    static private(set) var user: UserLink?
    static private(set) var advertisingId: String?
    static weak var delegate: OfferwallDelegate?
    static let attest = Attest()

    /// Call once at launch. Throws when the placement key is empty or the endpoint is not https.
    public static func initialize(_ config: OfferwallConfig) throws {
        if let problem = config.problem {
            throw RewardrailError(.invalidConfig, problem)
        }
        self.config = config
    }

    public static var isInitialized: Bool { config != nil }

    /// The user, signed by your server. Set it again (with a fresh signature) before each `showOfferwall`.
    public static func setUser(_ user: UserLink) {
        self.user = user
    }

    /// The IDFA, only after the user tapped "Allow" on your App Tracking Transparency prompt
    /// (`ATTrackingManager.trackingAuthorizationStatus == .authorized`). Pass nil when they take it back.
    /// The SDK never reads the IDFA itself; Rewardrail's server keeps only a hash of it.
    public static func setAdvertisingId(_ idfa: UUID?) {
        advertisingId = Checks.usableAdId(idfa)
    }

    /// Opens the offerwall over `presenter`. Problems come back in `OfferwallDelegate.offerwallDidFail`, never as a crash.
    public static func showOfferwall(from presenter: UIViewController, delegate: OfferwallDelegate? = nil) {
        let error: RewardrailError? = {
            if config == nil { return RewardrailError(.notInitialized, "Call Rewardrail.initialize() first, at launch.") }
            if user == nil { return RewardrailError(.noUser, "Call Rewardrail.setUser() with a user link signed by your server first.") }
            return nil
        }()
        if let error {
            DispatchQueue.main.async { delegate?.offerwallDidFail(error) }
            return
        }
        self.delegate = delegate
        let wall = OfferwallViewController()
        wall.modalPresentationStyle = .fullScreen
        presenter.present(wall, animated: true)
    }

    /// The wall URL for this user and device from Rewardrail's server; `done` runs on the main thread.
    static func openSession(_ done: @escaping (SessionResult) -> Void) {
        guard let config, let user else {
            done(.failed(RewardrailError(.notInitialized, "The offerwall was opened before Rewardrail.initialize() and setUser().")))
            return
        }
        let clientData = Checks.requestData(placementKey: config.placementKey, userId: user.userId, timestamp: user.timestamp)
        let device = DeviceSignals.collect()
        let app = DeviceSignals.app()
        let idfa = advertisingId
        attest.integrity(clientData: clientData, timeout: 4) { integrity in
            let request = SessionRequest(
                placementKey: config.placementKey, userId: user.userId, timestamp: user.timestamp, signature: user.signature,
                sdkVersion: version, app: app, device: device, advertisingId: idfa, integrity: integrity
            )
            SessionClient(endpoint: config.endpoint, sdkVersion: version).open(request) { result in
                if case let .opened(_, keyStatus) = result {
                    attest.serverSaid(keyStatus, sent: integrity)
                }
                DispatchQueue.main.async { done(result) }
            }
        }
    }
}
