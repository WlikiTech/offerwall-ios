import CryptoKit
import DeviceCheck
import Foundation

/// Apple App Attest (the iOS counterpart of Play Integrity). Works only when the app has the App Attest capability
/// (entitlement com.apple.developer.devicecheck.appattest-environment) and on a real device; otherwise the session
/// goes without it and the server says "not checked" (no flag).
///
/// First session of an install: a new key in the Secure Enclave, attested by Apple for this request ("pk|uid|ts").
/// Once Rewardrail's server knows the key, each session sends only an assertion signed by it. If the server does not
/// know the key (or the key is gone after a reinstall), a new key is attested next time.
final class Attest {
    private let keyIdKey = "com.rewardrail.offerwall.attestKeyId"
    private let knownKey = "com.rewardrail.offerwall.attestKeyKnown"
    private let queue = DispatchQueue(label: "com.rewardrail.offerwall.attest")
    private var unavailable = false   // this run: App Attest failed in a way a retry will not fix

    private var defaults: UserDefaults { .standard }

    /// `done` gets {key_id, attestation} or {key_id, assertion}, or nil; at most `timeout` seconds, on any queue.
    func integrity(clientData: Data, timeout: TimeInterval, done: @escaping ([String: String]?) -> Void) {
        let once = Once(done)
        queue.asyncAfter(deadline: .now() + timeout) { once.call(nil) }
        queue.async { [self] in
            let service = DCAppAttestService.shared
            guard service.isSupported, !unavailable else { return once.call(nil) }
            let hash = Data(SHA256.hash(data: clientData))

            if let keyId = defaults.string(forKey: keyIdKey), defaults.bool(forKey: knownKey) {
                service.generateAssertion(keyId, clientDataHash: hash) { [self] assertion, error in
                    if let assertion {
                        return once.call(["key_id": keyId, "assertion": assertion.base64EncodedString()])
                    }
                    if (error as? DCError)?.code == .invalidKey { forget() }   // gone after a reinstall: attest anew next time
                    once.call(nil)
                }
                return
            }

            service.generateKey { [self] keyId, error in
                guard let keyId else {
                    queue.async { self.unavailable = Self.permanent(error) }
                    return once.call(nil)
                }
                service.attestKey(keyId, clientDataHash: hash) { [self] object, error in
                    guard let object else {
                        queue.async { self.unavailable = Self.permanent(error) }
                        return once.call(nil)
                    }
                    defaults.set(keyId, forKey: keyIdKey)
                    defaults.set(false, forKey: knownKey)
                    once.call(["key_id": keyId, "attestation": object.base64EncodedString()])
                }
            }
        }
    }

    /// The server's word on the key it was sent: "known" (keep using it) or "unknown" (attest a new one next time).
    func serverSaid(_ status: String?, sent: [String: String]?) {
        guard let keyId = sent?["key_id"], keyId == defaults.string(forKey: keyIdKey) else { return }
        switch status {
        case "known": defaults.set(true, forKey: knownKey)
        case "unknown": forget()
        default: break
        }
    }

    private func forget() {
        defaults.removeObject(forKey: keyIdKey)
        defaults.removeObject(forKey: knownKey)
    }

    /// No App Attest capability in the app, or the device cannot do it: do not try again in this run.
    private static func permanent(_ error: Error?) -> Bool {
        (error as? DCError)?.code == .featureUnsupported || (error as? DCError)?.code == .invalidInput
    }
}

/// Calls the block once, whichever comes first (the answer or the timeout).
private final class Once {
    private var block: (([String: String]?) -> Void)?
    private let lock = NSLock()

    init(_ block: @escaping ([String: String]?) -> Void) {
        self.block = block
    }

    func call(_ value: [String: String]?) {
        lock.lock()
        let b = block
        block = nil
        lock.unlock()
        b?(value)
    }
}
