import Darwin
import MachO
import Security
import UIKit

/// What the SDK tells the server about the device. Only facts any app can read without asking the user: no IDFV,
/// no IDFA (unless the app passes it after ATT), no serial, phone number, location, contacts or list of apps.
/// No fingerprinting: nothing here is combined into an identifier on the device. Call on the main thread.
enum DeviceSignals {
    static var osVersion: String { UIDevice.current.systemVersion }

    static func collect() -> [String: Any] {
        let screen = UIScreen.main
        var out: [String: Any] = [
            "model": model(),
            "manufacturer": "Apple",
            "os_version": osVersion,
            "timezone": TimeZone.current.identifier,
            "screen": Checks.screen(width: Double(screen.nativeBounds.width), height: Double(screen.nativeBounds.height), scale: Double(screen.nativeScale)),
            "emulator": isSimulator,
            // the simulator sees the Mac's own files (/bin/bash, sshd): the check means something on a real iPhone only
            "rooted": !isSimulator && Checks.isJailbroken(fileExists: { FileManager.default.fileExists(atPath: $0) },
                                                          canWriteOutsideSandbox: canWriteOutsideSandbox, loadedLibraries: loadedLibraries()),
            "debuggable": debuggerAttached(),
            "vpn": Checks.isVpn(scopedInterfaces: scopedInterfaces()),
            "install_source": Checks.installSource(simulator: isSimulator,
                                                   hasProvisioningProfile: Bundle.main.path(forResource: "embedded", ofType: "mobileprovision") != nil,
                                                   receiptName: Bundle.main.appStoreReceiptURL?.lastPathComponent),
        ]
        if let locale = Checks.locale(language: Locale.current.languageCode, region: Locale.current.regionCode) {
            out["locale"] = locale
        }
        return out
    }

    /// package (bundle id), version "3.2 (41)", and app_id "TEAMID.bundle.id" for App Attest.
    static func app() -> [String: String] {
        let info = Bundle.main.infoDictionary ?? [:]
        var out: [String: String] = [:]
        out["package"] = Bundle.main.bundleIdentifier
        let short = info["CFBundleShortVersionString"] as? String
        let build = info["CFBundleVersion"] as? String
        out["version"] = [short, build.map { "(\($0))" }].compactMap { $0 }.joined(separator: " ").nilIfEmpty
        out["app_id"] = Checks.appId(accessGroup: keychainAccessGroup(), bundleId: Bundle.main.bundleIdentifier)
        return out
    }

    static var isSimulator: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }

    /// "iPhone15,2" (on the simulator, the model it imitates).
    private static func model() -> String {
        if let sim = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] { return sim }
        var info = utsname()
        uname(&info)
        return withUnsafeBytes(of: &info.machine) { raw in
            String(decoding: raw.prefix { $0 != 0 }, as: UTF8.self)
        }
    }

    /// A debugger is attached to the app (P_TRACED).
    private static func debuggerAttached() -> Bool {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&mib, UInt32(mib.count), &info, &size, nil, 0) == 0 else { return false }
        return (info.kp_proc.p_flag & P_TRACED) != 0
    }

    /// A sandboxed app cannot write to /private; a jailbroken phone often lets it.
    private static func canWriteOutsideSandbox() -> Bool {
        if isSimulator { return false }
        let path = "/private/rr-" + UUID().uuidString
        do {
            try "x".write(toFile: path, atomically: false, encoding: .utf8)
            try? FileManager.default.removeItem(atPath: path)
            return true
        } catch {
            return false
        }
    }

    private static func loadedLibraries() -> [String] {
        (0..<_dyld_image_count()).compactMap { i in _dyld_get_image_name(i).map { String(cString: $0) } }
    }

    private static func scopedInterfaces() -> [String] {
        guard let settings = CFNetworkCopySystemProxySettings()?.takeRetainedValue() as? [String: Any],
              let scoped = settings["__SCOPED__"] as? [String: Any] else { return [] }
        return Array(scoped.keys)
    }

    /// The keychain access group this app writes into by default: "TEAMID.…". One empty item, kept on this device only.
    private static func keychainAccessGroup() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.rewardrail.offerwall",
            kSecAttrAccount as String: "app-id",
            kSecReturnAttributes as String: true,
        ]
        var result: CFTypeRef?
        var status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound {
            var add = query
            add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            status = SecItemAdd(add as CFDictionary, &result)
        }
        guard status == errSecSuccess, let attrs = result as? [String: Any] else { return nil }
        return attrs[kSecAttrAccessGroup as String] as? String
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
