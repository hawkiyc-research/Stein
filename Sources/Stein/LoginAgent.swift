import Foundation
import ServiceManagement
import SteinCore

/// The OS owns the registration state. A previous launch cannot attest to the current install.
struct LoginAgent {
    enum Notice: Equatable {
        case approval
        case incomplete
        case unavailable(String?)

        var text: String {
            switch self {
            case .approval:
                return tr("請在「系統設定」允許 Stein 於背景執行。",
                          "Allow Stein to run in the background in System Settings.")
            case .incomplete:
                return tr("Stein 的登入服務檔案不完整，請重新安裝 Stein。",
                          "Login service files are missing or invalid. Reinstall Stein.")
            case .unavailable(let detail):
                let reason = detail.map { " (\($0))" } ?? ""
                return tr("無法確認登入服務已註冊\(reason)。按此重試。",
                          "Could not verify login registration\(reason). Click to retry.")
            }
        }
    }

    static let label = "app.stein.Stein.login"
    static let program = "Contents/MacOS/SteinLogin"

    static func hasPayload(at root: URL) -> Bool {
        let plist = root.appendingPathComponent("Contents/Library/LaunchAgents/\(label).plist")
        guard let data = try? Data(contentsOf:plist),
              let info = try? PropertyListSerialization.propertyList(from:data,format:nil) as? [String:Any],
              info["Label"] as? String == label, info["BundleProgram"] as? String == program,
              info["RunAtLoad"] as? Bool == true else { return false }
        return FileManager.default.isExecutableFile(atPath:root.appendingPathComponent(program).path)
    }

    static func bundled() -> Self {
        #if STEIN_LAB
        // Never register a test build with the user's login services.
        return Self(hasPayload:{ true },status:{ .enabled },register:{})
        #else
        let service = SMAppService.agent(plistName:label + ".plist")
        return Self(hasPayload:{ hasPayload(at:Bundle.main.bundleURL) },
                    status:{ service.status }, register:{ try service.register() })
        #endif
    }

    let hasPayload: () -> Bool
    let status: () -> SMAppService.Status
    let register: () throws -> Void
    private(set) var lastError: String? = nil

    mutating func check(registerIfMissing: Bool) -> Notice? {
        guard hasPayload() else { return .incomplete }
        var current = status()
        // Some first launches report notFound even when both bundled files are valid.
        // Never unregister or try to re-enable an item disabled in System Settings.
        if registerIfMissing && (current == .notRegistered || current == .notFound) {
            lastError = nil
            do { try register() }
            catch {
                let failure = error as NSError
                lastError = "\(failure.domain) \(failure.code)"
            }
            // A concurrent registration or a denied request may also change the status.
            current = status()
        }
        switch current {
        case .enabled:
            lastError = nil
            return nil
        case .requiresApproval:
            lastError = nil
            return .approval
        case .notFound, .notRegistered:
            return .unavailable(lastError)
        @unknown default:
            return .unavailable(nil)
        }
    }
}
