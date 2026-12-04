import CryptoKit
@testable import RewardrailOfferwall
import XCTest

final class ChecksTests: XCTestCase {
    func testRequestDataIsTheUserLinkTheServerHashes() {
        let data = Checks.requestData(placementKey: "pk_1", userId: "user 7", timestamp: 1_764_660_000)
        XCTAssertEqual(String(decoding: data, as: UTF8.self), "pk_1|user 7|1764660000")
        // App Attest's clientDataHash: the same as PHP hash('sha256', 'pk_1|user 7|1764660000') on the server
        XCTAssertEqual(SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined(),
                       "7af252a0c69ef97b01341cdeae2e65b06e534cbe4581bd5bd6ef8393ab723a92")
    }

    func testJailbreakIsFoundByFilesWritesOrInjectedCode() {
        let clean = Checks.isJailbroken(fileExists: { _ in false }, canWriteOutsideSandbox: { false },
                                        loadedLibraries: ["/usr/lib/libSystem.B.dylib", "/System/Library/Frameworks/UIKit.framework/UIKit"])
        XCTAssertFalse(clean)
        XCTAssertTrue(Checks.isJailbroken(fileExists: { $0 == "/var/jb" }, canWriteOutsideSandbox: { false }, loadedLibraries: []))
        XCTAssertTrue(Checks.isJailbroken(fileExists: { _ in false }, canWriteOutsideSandbox: { true }, loadedLibraries: []))
        XCTAssertTrue(Checks.isJailbroken(fileExists: { _ in false }, canWriteOutsideSandbox: { false }, loadedLibraries: ["/usr/lib/TweakInject/x.dylib"]))
        XCTAssertTrue(Checks.isJailbroken(fileExists: { _ in false }, canWriteOutsideSandbox: { false }, loadedLibraries: ["/private/var/FridaGadget.dylib"]))
    }

    func testVpnAndInstallSource() {
        XCTAssertTrue(Checks.isVpn(scopedInterfaces: ["en0", "utun3"]))
        XCTAssertTrue(Checks.isVpn(scopedInterfaces: ["ipsec0"]))
        XCTAssertFalse(Checks.isVpn(scopedInterfaces: ["en0", "pdp_ip0"]))
        XCTAssertEqual(Checks.installSource(simulator: true, hasProvisioningProfile: true, receiptName: nil), "simulator")
        XCTAssertEqual(Checks.installSource(simulator: false, hasProvisioningProfile: true, receiptName: "sandboxReceipt"), "provisioned")
        XCTAssertEqual(Checks.installSource(simulator: false, hasProvisioningProfile: false, receiptName: "sandboxReceipt"), "testflight")
        XCTAssertEqual(Checks.installSource(simulator: false, hasProvisioningProfile: false, receiptName: "receipt"), "app_store")
    }

    func testFormatsTheServerAccepts() {
        XCTAssertEqual(Checks.screen(width: 1179, height: 2556, scale: 3), "1179x2556@3")
        XCTAssertEqual(Checks.screen(width: 828, height: 1792, scale: 2.5), "828x1792@2.5")
        XCTAssertEqual(Checks.locale(language: "en", region: "IN"), "en-IN")
        XCTAssertEqual(Checks.locale(language: "hi", region: nil), "hi")
        XCTAssertNil(Checks.locale(language: nil, region: "IN"))
    }

    func testOnlyARealIdfaIsSent() {
        XCTAssertNil(Checks.usableAdId(nil))
        XCTAssertNil(Checks.usableAdId(UUID(uuidString: "00000000-0000-0000-0000-000000000000")))
        XCTAssertEqual(Checks.usableAdId(UUID(uuidString: "6D92078A-8246-4BA4-AE5B-76104861E7DC")), "6d92078a-8246-4ba4-ae5b-76104861e7dc")
    }

    func testAppIdComesFromTheTeamPrefixOfTheAccessGroup() {
        XCTAssertEqual(Checks.appId(accessGroup: "ABCDE12345.com.example.app", bundleId: "com.example.app"), "ABCDE12345.com.example.app")
        XCTAssertEqual(Checks.appId(accessGroup: "ABCDE12345.com.example.shared", bundleId: "com.example.app"), "ABCDE12345.com.example.app")
        XCTAssertNil(Checks.appId(accessGroup: "test", bundleId: "com.example.app"))
        XCTAssertNil(Checks.appId(accessGroup: "abcde12345.x", bundleId: "com.example.app"))
        XCTAssertNil(Checks.appId(accessGroup: nil, bundleId: "com.example.app"))
    }

    func testOnlyHttpsOrALocalServer() {
        XCTAssertTrue(Checks.isLocalEndpoint("http://127.0.0.1:8200"))
        XCTAssertTrue(Checks.isLocalEndpoint("http://192.168.1.20:8200"))
        XCTAssertFalse(Checks.isLocalEndpoint("http://rewardrail.example"))
        XCTAssertNotNil(OfferwallConfig(placementKey: "pk", endpoint: "http://rewardrail.example").problem)
        XCTAssertNotNil(OfferwallConfig(placementKey: "  ").problem)
        XCTAssertNil(OfferwallConfig(placementKey: "pk", endpoint: "https://rewardrail.example/").problem)
        XCTAssertEqual(OfferwallConfig(placementKey: "pk", endpoint: "https://rewardrail.example/").endpoint, "https://rewardrail.example")
        XCTAssertThrowsError(try Rewardrail.initialize(OfferwallConfig(placementKey: "")))
    }
}

final class SessionTests: XCTestCase {
    private func link() throws -> UserLink {
        try UserLink(userId: "u1", timestamp: 1_764_660_000, signature: String(repeating: "AB", count: 32))
    }

    func testTheUserLinkIsCheckedAndNeverPrintsItsSignature() throws {
        let l = try link()
        XCTAssertEqual(l.signature, String(repeating: "ab", count: 32))
        XCTAssertFalse(String(describing: l).contains("ab"))
        XCTAssertThrowsError(try UserLink(userId: "", timestamp: 1, signature: String(repeating: "a", count: 64)))
        XCTAssertThrowsError(try UserLink(userId: "u", timestamp: 1, signature: "xyz"))
        XCTAssertThrowsError(try UserLink(userId: String(repeating: "u", count: 121), timestamp: 1, signature: String(repeating: "a", count: 64)))
    }

    func testTheRequestHasWhatTheServerReads() throws {
        let l = try link()
        let r = SessionRequest(placementKey: "pk_1", userId: l.userId, timestamp: l.timestamp, signature: l.signature, sdkVersion: "0.1.0",
                               app: ["package": "com.t", "app_id": "ABCDE12345.com.t"], device: ["model": "iPhone15,2", "emulator": false],
                               advertisingId: nil, integrity: ["key_id": "k", "assertion": "a"])
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(r.body())) as? [String: Any])
        XCTAssertEqual(json["pk"] as? String, "pk_1")
        XCTAssertEqual((json["ts"] as? NSNumber)?.int64Value, 1_764_660_000)
        XCTAssertEqual((json["sdk"] as? [String: String])?["platform"], "ios")
        XCTAssertEqual((json["integrity"] as? [String: String])?["assertion"], "a")
        XCTAssertNil(json["did"])   // no IDFA unless the app gave one
    }

    func testTheServersAnswerBecomesAResult() {
        let ok = SessionResult.parse(status: 200, body: Data(#"{"ok":true,"wall_url":"https://w.example/wall/pk?uid=u","expires_in":900,"integrity":{"key":"known"}}"#.utf8))
        guard case let .opened(url, key) = ok else { return XCTFail("expected opened") }
        XCTAssertEqual(url.host, "w.example")
        XCTAssertEqual(key, "known")

        let cases: [(Int, String, RewardrailError.Code)] = [
            (401, #"{"ok":false,"error":"bad_signature","message":"Not signed"}"#, .badSignature),
            (403, #"{"ok":false,"error":"not_live","message":"Paused"}"#, .notLive),
            (429, "", .rateLimited),
            (500, "<html>", .server),
            (200, #"{"ok":true,"wall_url":"javascript:alert(1)"}"#, .server),
        ]
        for (status, body, code) in cases {
            guard case let .failed(error) = SessionResult.parse(status: status, body: Data(body.utf8)) else { return XCTFail("expected failed for \(status)") }
            XCTAssertEqual(error.code, code)
        }
        if case let .failed(error) = SessionResult.parse(status: 401, body: Data(#"{"ok":false,"error":"bad_signature","message":"Not signed"}"#.utf8)) {
            XCTAssertEqual(error.message, "Not signed")
        }
    }

    func testOnlyTheWallsOwnMessagesCount() {
        XCTAssertEqual(BridgeEvent.parse(#"{"source":"rewardrail-offerwall","event":"offer_started","data":{"offer_id":"of_12"}}"#),
                       BridgeEvent(event: "offer_started", offerId: "of_12"))
        XCTAssertEqual(BridgeEvent.parse(#"{"source":"rewardrail-offerwall","event":"ready","data":{"offers":3}}"#)?.event, "ready")
        XCTAssertNil(BridgeEvent.parse(#"{"source":"someone-else","event":"close"}"#))
        XCTAssertNil(BridgeEvent.parse(#"{"source":"rewardrail-offerwall","event":"<script>"}"#))
        XCTAssertNil(BridgeEvent.parse("not json"))
    }
}

final class UrlRouterTests: XCTestCase {
    func testTheWallStaysOffersLeaveScriptsAreDropped() {
        let host = "w.example"
        XCTAssertEqual(UrlRouter.route(URL(string: "https://w.example/wall/pk?tab=progress"), wallHost: host), .wall)
        XCTAssertEqual(UrlRouter.route(URL(string: "https://W.EXAMPLE/c/1"), wallHost: host), .wall)
        XCTAssertEqual(UrlRouter.route(URL(string: "https://apps.apple.com/app/id123"), wallHost: host), .external)
        XCTAssertEqual(UrlRouter.route(URL(string: "https://tracker.example/click?id=1"), wallHost: host), .external)
        XCTAssertEqual(UrlRouter.route(URL(string: "itms-apps://apps.apple.com/app/id123"), wallHost: host), .external)
        XCTAssertEqual(UrlRouter.route(URL(string: "upi://pay?pa=x"), wallHost: host), .external)
        XCTAssertEqual(UrlRouter.route(URL(string: "javascript:alert(1)"), wallHost: host), .block)
        XCTAssertEqual(UrlRouter.route(URL(string: "file:///etc/hosts"), wallHost: host), .block)
        XCTAssertEqual(UrlRouter.route(nil, wallHost: host), .block)
    }
}
