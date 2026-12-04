import UIKit

/// POST /sdk/v1/session over URLSession (ephemeral: no cookies or cache kept). Redirects are not followed.
final class SessionClient: NSObject, URLSessionTaskDelegate {
    private let endpoint: String
    private let sdkVersion: String

    init(endpoint: String, sdkVersion: String) {
        self.endpoint = endpoint
        self.sdkVersion = sdkVersion
    }

    /// `done` runs on a background queue.
    func open(_ request: SessionRequest, done: @escaping (SessionResult) -> Void) {
        guard let url = URL(string: endpoint + "/sdk/v1/session"), let body = request.body() else {
            done(.failed(RewardrailError(.invalidConfig, "The endpoint is not a valid address.")))
            return
        }
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        req.httpMethod = "POST"
        req.httpBody = body
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("Rewardrail-iOS/\(sdkVersion) (iOS \(DeviceSignals.osVersion))", forHTTPHeaderField: "User-Agent")

        let session = URLSession(configuration: .ephemeral, delegate: self, delegateQueue: nil)
        session.dataTask(with: req) { data, response, error in
            defer { session.finishTasksAndInvalidate() }
            if error != nil {
                done(.failed(RewardrailError(.network, "No internet, or Rewardrail could not be reached.")))
                return
            }
            done(SessionResult.parse(status: (response as? HTTPURLResponse)?.statusCode ?? 0, body: data))
        }.resume()
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}
