import Foundation
import LocalAuthentication

/// Touch ID, Face ID or — if those fail — the device's own password. The lock covers the app; it does NOT
/// cover the folder of original papers in iCloud Drive (Settings says so plainly).
enum LockGate {
    static func unlock() async -> Bool {
        if RunMode.isUITest { return true }
        let context = LAContext()
        var error: NSError?
        // A device with no password set at all cannot ask; it opens, and How it works says a password should be set.
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else { return true }
        return (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Öppna AMS Health Mgt")) ?? false
    }
    /// "Touch ID", "Face ID" or "lösenordet" — for the words on the lock page.
    static var methodName: String {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch context.biometryType {
        case .touchID: return "Touch ID"
        case .faceID: return "Face ID"
        case .opticID: return "Optic ID"
        default: return "lösenordet"
        }
    }
}
