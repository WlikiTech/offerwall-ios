import Foundation

/// The device checks and small formats, as pure functions so they run in unit tests. Each check is a hint for the
/// server, never a decision: the server only marks the user's clicks for review, nothing is refused on the device.
enum Checks {
    /// Files and folders that exist only on a jailbroken iPhone (rootful and rootless jailbreaks, package managers).
    static let jailbreakPaths = [
        "/Applications/Cydia.app", "/Applications/Sileo.app", "/Applications/Zebra.app", "/Applications/FakeCarrier.app",
        "/Library/MobileSubstrate/MobileSubstrate.dylib", "/Library/MobileSubstrate/DynamicLibraries",
        "/usr/sbin/sshd", "/usr/bin/sshd", "/usr/libexec/sftp-server", "/bin/bash", "/etc/apt", "/private/var/lib/apt",
        "/private/var/lib/cydia", "/private/var/stash", "/var/jb", "/var/binpack", "/usr/lib/TweakInject",
        "/usr/lib/libhooker.dylib", "/usr/lib/libsubstitute.dylib", "/.bootstrapped", "/.installed_dopamine",
    ]

    /// Code injected into the app's process by tweak loaders or instrumentation (lowercased name parts).
    static let injectedLibraries = ["mobilesubstrate", "substrate", "tweakinject", "libhooker", "substitute", "cycript", "frida", "sslkillswitch", "ellekit"]

    static func isJailbroken(fileExists: (String) -> Bool, canWriteOutsideSandbox: () -> Bool, loadedLibraries: [String]) -> Bool {
        if jailbreakPaths.contains(where: fileExists) { return true }
        if canWriteOutsideSandbox() { return true }
        let libs = loadedLibraries.map { $0.lowercased() }
        return libs.contains { lib in injectedLibraries.contains { lib.contains($0) } }
    }

    /// A VPN or tunnel is the route: the system proxy settings list a scoped interface of a tunnel kind.
    static func isVpn(scopedInterfaces: [String]) -> Bool {
        scopedInterfaces.contains { name in ["tap", "tun", "ppp", "ipsec", "utun"].contains { name.lowercased().hasPrefix($0) } }
    }

    /// How the app was installed: simulator, provisioned (Xcode / ad hoc / enterprise: an embedded provisioning
    /// profile), testflight (sandbox receipt without a profile) or app_store.
    static func installSource(simulator: Bool, hasProvisioningProfile: Bool, receiptName: String?) -> String {
        if simulator { return "simulator" }
        if hasProvisioningProfile { return "provisioned" }
        if receiptName == "sandboxReceipt" { return "testflight" }
        return "app_store"
    }

    /// The request the integrity proof is made for: "pk|uid|ts", the same as the server's SdkSessions.
    static func requestData(placementKey: String, userId: String, timestamp: Int64) -> Data {
        Data("\(placementKey)|\(userId)|\(timestamp)".utf8)
    }

    /// A real IDFA: not nil and not the all-zero id of "not allowed". Lowercase.
    static func usableAdId(_ id: UUID?) -> String? {
        guard let id else { return nil }
        let s = id.uuidString.lowercased()
        return s.contains(where: { $0 != "0" && $0 != "-" }) ? s : nil
    }

    /// "1179x2556@3"
    static func screen(width: Double, height: Double, scale: Double) -> String {
        let s = scale == scale.rounded() ? String(Int(scale)) : String(format: "%g", scale)
        return "\(Int(width))x\(Int(height))@\(s)"
    }

    /// "en-IN", "hi"
    static func locale(language: String?, region: String?) -> String? {
        guard let language, !language.isEmpty else { return nil }
        guard let region, !region.isEmpty else { return language }
        return "\(language)-\(region)"
    }

    /// The app id App Attest signs for: "TEAMID.bundle.id", from the keychain access group the app writes into.
    static func appId(accessGroup: String?, bundleId: String?) -> String? {
        guard let accessGroup, let bundleId, let dot = accessGroup.firstIndex(of: ".") else { return nil }
        let team = accessGroup[..<dot]
        guard team.count == 10, team.allSatisfy({ $0.isASCII && ($0.isUppercase || $0.isNumber) }) else { return nil }
        return "\(team).\(bundleId)"
    }

    /// http is allowed only for a server on this computer or the local network (a test server).
    static func isLocalEndpoint(_ url: String) -> Bool {
        url.range(of: #"^http://(127\.0\.0\.1|localhost|192\.168\.\d+\.\d+|10\.\d+\.\d+\.\d+)(:\d+)?$"#, options: .regularExpression) != nil
    }
}
