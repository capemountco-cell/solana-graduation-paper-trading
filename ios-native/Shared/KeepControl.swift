import AppIntents
import Foundation
import Security
#if canImport(ActivityKit)
import ActivityKit
#endif

/// PIN-protected bot actions (server function solbot-control). The PIN is kept in the app's Keychain only.
enum SolbotControl {
    static let url = URL(string: "https://qxicmbqqyedtggaowvrr.supabase.co/functions/v1/solbot-control")!

    /// sends one action; returns (ok, message from the server)
    static func send(pin: String, action: String) async -> (ok: Bool, why: String) {
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["pin": pin, "action": action])
        do {
            let (data, _) = try await URLSession.shared.data(for: req)
            let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
            return ((obj["ok"] as? Bool) ?? false, (obj["why"] as? String) ?? "")
        } catch {
            return (false, "Can't reach the bot")
        }
    }
}

/// The control PIN in the Keychain (this device only).
enum PinStore {
    private static let service = "solbot.control.pin"

    static func read() -> String? {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }

    static func set(_ pin: String) {
        clear()
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                kSecValueData as String: Data(pin.utf8),
                                kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        SecItemAdd(q as CFDictionary, nil)
    }

    static func clear() {
        SecItemDelete([kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service] as CFDictionary)
    }

    static var isSet: Bool { read() != nil }
}

/// "Keep it" on the Lock Screen banner: runs in the app's process (LiveActivityIntent), so it can read the Keychain.
/// The bot then holds the open real coin(s) up to 3 hours without the 25%-off-peak sell; stop and profit floors stay.
struct KeepCoinIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Keep this coin"
    static var description = IntentDescription("Tell Solbot to keep holding the open coin.")
    static var openAppWhenRun: Bool = false

    init() {}

    func perform() async throws -> some IntentResult {
        guard let pin = PinStore.read() else { return .result() }
        let r = await SolbotControl.send(pin: pin, action: "keep")
        #if canImport(ActivityKit)
        if r.ok {
            for activity in Activity<SolbotActivityAttributes>.activities {
                var state = activity.content.state
                state.keepOn = true
                await activity.update(ActivityContent(state: state, staleDate: nil))
            }
        }
        #endif
        return .result()
    }
}
