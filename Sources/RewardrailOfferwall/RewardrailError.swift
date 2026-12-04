import Foundation

/// Why the offerwall did not open, or why a setting was refused.
public struct RewardrailError: Error, Equatable, CustomStringConvertible {
    public enum Code: String, Equatable {
        /// `Rewardrail.initialize` was not called.
        case notInitialized
        /// The placement key is empty or the endpoint is not https.
        case invalidConfig
        /// `Rewardrail.setUser` was not called.
        case noUser
        /// The user link is malformed (empty or too long user id, signature not 64 hex characters).
        case invalidUserLink
        /// The user link is not signed with this app's secret, or it is older than 15 minutes.
        case badSignature
        /// The app is not live on Rewardrail yet (or was paused).
        case notLive
        /// No internet, or Rewardrail could not be reached.
        case network
        /// Too many opens in a short time.
        case rateLimited
        /// Rewardrail answered with an error.
        case server
    }

    public let code: Code
    public let message: String

    init(_ code: Code, _ message: String) {
        self.code = code
        self.message = message
    }

    public var description: String { "RewardrailError(\(code.rawValue): \(message))" }
}
