import Foundation

/// The body of POST /sdk/v1/session (the server's Sdk\SessionController).
struct SessionRequest {
    let placementKey: String
    let userId: String
    let timestamp: Int64
    let signature: String
    let sdkVersion: String
    let app: [String: String]
    let device: [String: Any]
    let advertisingId: String?
    let integrity: [String: String]?

    func json() -> [String: Any] {
        var out: [String: Any] = [
            "pk": placementKey, "uid": userId, "ts": timestamp, "sig": signature.lowercased(),
            "sdk": ["platform": "ios", "version": sdkVersion],
            "app": app, "device": device,
        ]
        if let advertisingId { out["did"] = advertisingId }
        if let integrity { out["integrity"] = integrity }
        return out
    }

    func body() -> Data? {
        try? JSONSerialization.data(withJSONObject: json(), options: [])
    }
}

enum SessionResult {
    /// keyStatus: the server's word on the App Attest key, "known" or "unknown" (nil when none was sent).
    case opened(wallURL: URL, keyStatus: String?)
    case failed(RewardrailError)

    /// The server's answer: {"ok":true,"wall_url":…} or {"ok":false,"error":"bad_signature","message":…}.
    static func parse(status: Int, body: Data?) -> SessionResult {
        let json = body.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]
        if (200...299).contains(status), json?["ok"] as? Bool == true,
           let s = json?["wall_url"] as? String, let url = URL(string: s), ["https", "http"].contains(url.scheme?.lowercased() ?? "") {
            let key = (json?["integrity"] as? [String: Any])?["key"] as? String
            return .opened(wallURL: url, keyStatus: key)
        }
        let message = (json?["message"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "Rewardrail answered HTTP \(status)."
        let error = json?["error"] as? String
        let code: RewardrailError.Code
        switch true {
        case status == 429: code = .rateLimited
        case error == "bad_signature" || status == 401: code = .badSignature
        case error == "not_live" || status == 403: code = .notLive
        default: code = .server
        }
        return .failed(RewardrailError(code, message))
    }
}

/// A message the wall page sent through the script bridge: {"source":"rewardrail-offerwall","event":…,"data":{…}}.
struct BridgeEvent: Equatable {
    let event: String
    let offerId: String?

    static func parse(_ body: Any) -> BridgeEvent? {
        let object: Any?
        if let s = body as? String {
            object = try? JSONSerialization.jsonObject(with: Data(s.utf8))
        } else {
            object = body
        }
        guard let json = object as? [String: Any], json["source"] as? String == "rewardrail-offerwall",
              let event = json["event"] as? String, event.range(of: "^[a-z_]{1,40}$", options: .regularExpression) != nil else { return nil }
        let data = json["data"] as? [String: Any]
        var offer: String?
        if let v = data?["offer_id"] {
            let s = "\(v)"
            offer = s.isEmpty ? nil : s
        }
        return BridgeEvent(event: event, offerId: offer)
    }
}
