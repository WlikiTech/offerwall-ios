# CocoaPods spec for the iOS SDK. CocoaPods trunk no longer takes new pods, so this is not published there: it is
# what the Flutter, React Native and Unity wrappers use (pod 'RewardrailOfferwall', :path => … or :git => …).
# Native iOS apps should use Swift Package Manager (Package.swift).
Pod::Spec.new do |s|
  s.name             = 'RewardrailOfferwall'
  s.version          = '0.1.0'
  s.summary          = 'Rewardrail offerwall for iOS apps.'
  s.description      = 'Opens the Rewardrail offerwall in a WKWebView, with device checks and App Attest. Rewards go to your server.'
  s.homepage         = 'https://offer.trackopia.in/docs'
  s.license          = { :type => 'Proprietary', :text => 'Copyright Rewardrail. All rights reserved.' }
  s.author           = 'Rewardrail'
  s.source           = { :git => 'https://github.com/WlikiTech/offerwall-ios.git', :tag => s.version.to_s }   # the public repo, once created
  s.platform         = :ios, '14.0'
  s.swift_version    = '5.7'
  s.source_files     = 'Sources/RewardrailOfferwall/**/*.swift'
  s.resource_bundles = { 'RewardrailOfferwallPrivacy' => ['Sources/RewardrailOfferwall/PrivacyInfo.xcprivacy'] }
  s.frameworks       = 'UIKit', 'WebKit', 'DeviceCheck', 'CryptoKit', 'Security'
end
