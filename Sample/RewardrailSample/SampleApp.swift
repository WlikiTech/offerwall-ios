import RewardrailOfferwall
import SwiftUI

/// Rewardrail's sample app: opens the offerwall for a test user and lists what the offerwall reports.
///
/// Settings come from the fields on screen (remembered) or from launch arguments, e.g. in Xcode › Scheme › Run ›
/// Arguments: -endpoint http://127.0.0.1:8200 -placementKey pk_… -secret … -userId demo-1 -autoOpen YES
@main
struct SampleApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
