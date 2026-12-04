# Rewardrail Offerwall — iOS SDK

Opens the Rewardrail offerwall in your app. iOS 14 or later, Swift Package Manager or CocoaPods, no other libraries
(UIKit, WebKit, DeviceCheck and CryptoKit only).

## 1. Add it

**Swift Package Manager:** Xcode › File › Add Package Dependencies… › `https://github.com/WlikiTech/offerwall-ios`,
version 0.1.0 › add **RewardrailOfferwall** to your app target.

**CocoaPods:** the pod is not on the CocoaPods trunk (it takes no new pods), so name its repository in your `Podfile`:

```ruby
platform :ios, '14.0'
pod 'RewardrailOfferwall', :git => 'https://github.com/WlikiTech/offerwall-ios.git', :tag => '0.1.0'
```

The Flutter, React Native and Unity plugins use this pod.

## 2. Start it once

```swift
import RewardrailOfferwall

// application(_:didFinishLaunchingWithOptions:), or your SwiftUI App's init
var config = OfferwallConfig(placementKey: "pk_…")          // Apps & pages › your iOS app › Keys
config.loaderBackgroundColor = UIColor(named: "Brand")
config.loaderLogo = UIImage(named: "Logo")
try Rewardrail.initialize(config)
```

## 3. Open the offerwall

Your server signs the user (the app secret must never be inside the app):

```
signature = HMAC-SHA256( placementKey + "|" + userId + "|" + timestamp , appSecret )   // lowercase hex
```

A signature is good for 15 minutes, so ask your server for a fresh one when the user taps "Earn coins":

```swift
let link = try await myApi.rewardrailLink()            // { userId, timestamp, signature } from your server
Rewardrail.setUser(try UserLink(userId: link.userId, timestamp: link.timestamp, signature: link.signature))
Rewardrail.showOfferwall(from: viewController, delegate: self)

extension EarnViewController: OfferwallDelegate {
    func offerwallDidClose() { refreshCoinsFromServer() }
    func offerwallDidFail(_ error: RewardrailError) { print(error) }
    // also: offerwallDidShow(), offerwallDidStartOffer(_ offerId: String)
}
```

The delegate is held weakly: keep it alive (a view controller or a long-lived object). From SwiftUI, present from
the window's top view controller.

## 4. Rewards

Rewards go **to your server**, by the reward callback you set in the panel (Apps & pages › your app › Callback).
Add coins there, never in the app. Refresh the user's balance in `offerwallDidClose()`.

## App Attest (recommended)

Signing & Capabilities › **+ Capability › App Attest**. Then each install proves to Rewardrail, through Apple, that it
is your real app on a real iPhone; fake or modified apps are caught and their clicks marked for review. Without it
the offerwall still works and the check shows "not checked" (no penalty). Your panel's bundle id must match the app.

## IDFA (optional)

The SDK never reads the IDFA and does not link AdSupport. To send it (better fraud checks, higher payouts on some
offers), show your App Tracking Transparency prompt, and when the user taps Allow:

```swift
if ATTrackingManager.trackingAuthorizationStatus == .authorized {
    Rewardrail.setAdvertisingId(ASIdentifierManager.shared().advertisingIdentifier)
}
```

Call `Rewardrail.setAdvertisingId(nil)` if they take it back. Rewardrail's server keeps only a hash of it.

## What the SDK sends

Model ("iPhone15,2"), iOS version, language, time zone, screen size, your app's bundle id, version and Team ID, how
the app was installed (App Store, TestFlight, a development / ad hoc build, simulator), yes/no checks (simulator,
jailbroken, debugger attached, VPN on), and the App Attest proof.
**Never:** IDFV, IDFA (unless you pass it), serial number, phone number, location, contacts or the list of apps.
Nothing is combined into a fingerprint on the device. Checks never block a user: they only mark clicks for review.

The SDK keeps two small values in UserDefaults (its App Attest key id) and one empty keychain item (to read your Team
ID for App Attest). Its privacy manifest (PrivacyInfo.xcprivacy) is included. For your App Store privacy details:
"Identifiers › Device ID" (only if you pass the IDFA), "Usage Data › Product Interaction" and "Diagnostics › Other
Diagnostic Data"; linked to the user, used for App Functionality (fraud prevention), not for tracking.

## Working on the SDK

```
cd sdk/ios
xcodebuild -scheme RewardrailOfferwall -destination 'platform=iOS Simulator,name=iPhone 15' test   # unit tests
open Sample/RewardrailSample.xcodeproj                                                             # the sample app
```

The sample takes the endpoint, placement key, app secret and user id in its fields, or as launch arguments
(`-endpoint http://127.0.0.1:8200 -placementKey pk_… -secret … -userId demo-1 -autoOpen YES`), and signs in the app
**only because it is a demo**. The simulator reaches a server on this Mac at 127.0.0.1. For a local server set
`TRACKING_LOCAL_COUNTRY=IN` in the Laravel `.env` (local only), otherwise India-only offers are hidden. App Attest
works only on a real iPhone with a signing team.

Before a release: set `Rewardrail.defaultEndpoint` to the production https address, bump `Rewardrail.version`, and
publish `sdk/ios` as its own git repository (Swift Package Manager needs Package.swift at the repository root) with a
version tag.
