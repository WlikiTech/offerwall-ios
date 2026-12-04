import Foundation

/// Who is opening the offerwall, signed by the app's own server (the app secret must never be inside the app):
///
///     signature = HMAC-SHA256( placementKey + "|" + userId + "|" + timestamp , appSecret )   → lowercase hex
///
/// It is the same signature as a web wall link. A signature is good for 15 minutes, so fetch a fresh one from your
/// server each time before `Rewardrail.showOfferwall`.
public struct UserLink: Equatable, CustomStringConvertible {
    /// Your id for the user (the same id comes back in the reward callback as {user_id}).
    public let userId: String
    /// Unix seconds when your server signed it.
    public let timestamp: Int64
    /// 64 hex characters.
    public let signature: String

    public init(userId: String, timestamp: Int64, signature: String) throws {
        let id = userId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty, id.count <= 120 else {
            throw RewardrailError(.invalidUserLink, "userId must be 1–120 characters.")
        }
        guard signature.count == 64, signature.allSatisfy(\.isHexDigit) else {
            throw RewardrailError(.invalidUserLink, "signature must be 64 hex characters (HMAC-SHA256).")
        }
        self.userId = id
        self.timestamp = timestamp
        self.signature = signature.lowercased()
    }

    /// Never prints the signature.
    public var description: String { "UserLink(userId: \(userId), timestamp: \(timestamp))" }
}
