import Foundation

/// What happens on the offerwall, on the main thread. Every method is optional.
///
/// Rewards are not reported here: Rewardrail sends them to your server (the app's reward callback), which is the only
/// place a user's coins should be added. Refresh the user's balance from your server in `offerwallDidClose()`.
public protocol OfferwallDelegate: AnyObject {
    /// The offers are on screen.
    func offerwallDidShow()

    /// The user closed the offerwall.
    func offerwallDidClose()

    /// The user started an offer; the App Store or the advertiser's page opens next.
    func offerwallDidStartOffer(_ offerId: String)

    /// The offerwall could not open. `error.message` says why, in words you can log.
    func offerwallDidFail(_ error: RewardrailError)
}

public extension OfferwallDelegate {
    func offerwallDidShow() {}
    func offerwallDidClose() {}
    func offerwallDidStartOffer(_ offerId: String) {}
    func offerwallDidFail(_ error: RewardrailError) {}
}
