// swift-tools-version:5.7
import PackageDescription

// Rewardrail Offerwall for iOS. No dependencies: UIKit, WebKit, DeviceCheck (App Attest) and CryptoKit only.
let package = Package(
    name: "RewardrailOfferwall",
    platforms: [.iOS(.v14)],
    products: [
        .library(name: "RewardrailOfferwall", targets: ["RewardrailOfferwall"]),
    ],
    targets: [
        .target(
            name: "RewardrailOfferwall",
            path: "Sources/RewardrailOfferwall",
            resources: [.copy("PrivacyInfo.xcprivacy")]
        ),
        .testTarget(
            name: "RewardrailOfferwallTests",
            dependencies: ["RewardrailOfferwall"],
            path: "Tests/RewardrailOfferwallTests"
        ),
    ]
)
