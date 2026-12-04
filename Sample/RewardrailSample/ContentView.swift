import CryptoKit
import RewardrailOfferwall
import SwiftUI

struct ContentView: View {
    @AppStorage("endpoint") private var endpoint = Rewardrail.defaultEndpoint
    @AppStorage("placementKey") private var placementKey = ""
    @AppStorage("secret") private var secret = ""
    @AppStorage("userId") private var userId = "demo-1"
    @StateObject private var log = EventLog()
    @State private var autoOpened = false   // onAppear runs again whenever the offerwall closes

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("App"), footer: Text("From Rewardrail: Apps & pages › your iOS app › Keys.")) {
                    TextField("Endpoint", text: $endpoint).textInputAutocapitalization(.never).keyboardType(.URL)
                    TextField("Placement key", text: $placementKey).textInputAutocapitalization(.never)
                    SecureField("App secret", text: $secret)
                }
                Section(header: Text("User"), footer: Text("Only this sample signs in the app. A real app gets the signature from its own server.")) {
                    TextField("User id", text: $userId).textInputAutocapitalization(.never)
                }
                Section {
                    Button("Open offerwall", action: open).disabled(placementKey.isEmpty || secret.isEmpty || userId.isEmpty)
                }
                Section(header: Text("What the offerwall reported")) {
                    if log.lines.isEmpty { Text("Nothing yet").foregroundColor(.secondary) }
                    ForEach(log.lines.indices.reversed(), id: \.self) { Text(log.lines[$0]).font(.footnote.monospaced()) }
                }
            }
            .navigationTitle("Rewardrail Sample")
        }
        .onAppear {
            if UserDefaults.standard.bool(forKey: "autoOpen"), !autoOpened {
                autoOpened = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { open() }
            }
        }
    }

    private func open() {
        do {
            try Rewardrail.initialize(OfferwallConfig(placementKey: placementKey, endpoint: endpoint))
            let ts = Int64(Date().timeIntervalSince1970)
            Rewardrail.setUser(try UserLink(userId: userId, timestamp: ts, signature: sign("\(placementKey)|\(userId)|\(ts)")))
        } catch {
            log.add("setup: \(error)")
            return
        }
        guard let top = topViewController() else { return log.add("no window to present from") }
        Rewardrail.showOfferwall(from: top, delegate: log)
    }

    /// Demo only: a real app asks its server for the signature; the secret never ships in an app.
    private func sign(_ message: String) -> String {
        let mac = HMAC<SHA256>.authenticationCode(for: Data(message.utf8), using: SymmetricKey(data: Data(secret.utf8)))
        return mac.map { String(format: "%02x", $0) }.joined()
    }

    private func topViewController() -> UIViewController? {
        let window = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
        var top = window?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
}

final class EventLog: ObservableObject, OfferwallDelegate {
    @Published private(set) var lines: [String] = []

    func add(_ line: String) {
        let stamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        lines.append("\(stamp)  \(line)")
        NSLog("RewardrailSample: %@", line)
    }

    func offerwallDidShow() { add("showed") }
    func offerwallDidClose() { add("closed") }
    func offerwallDidStartOffer(_ offerId: String) { add("offer started: \(offerId)") }
    func offerwallDidFail(_ error: RewardrailError) { add("failed: \(error)") }
}
