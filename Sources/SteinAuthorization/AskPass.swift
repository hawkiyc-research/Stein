import Foundation
import Darwin
import Security
import notify

/// One cancellation bit for one Homebrew invocation. No user input crosses this channel.
public final class AuthorizationSignal: Sendable {
    public enum State: UInt64 { case active = 1, cancelled, unavailable }
    private let handle: Int32
    public let id: UUID

    private init?(id: UUID) {
        self.id = id
        var registration: Int32 = 0
        let key = "app.stein.Stein.askpass." + id.uuidString
        guard notify_register_check(key,&registration) == 0 else { return nil }
        handle = registration
    }

    deinit { notify_cancel(handle) }

    public static func create() -> AuthorizationSignal? {
        guard let signal = AuthorizationSignal(id:UUID()),
              notify_set_state(signal.handle,State.active.rawValue) == 0 else { return nil }
        return signal
    }

    public static func attach(_ value: String) -> AuthorizationSignal? {
        guard let id = UUID(uuidString:value), let signal = AuthorizationSignal(id:id),
              signal.state == .active else { return nil }
        return signal
    }

    public var state: State {
        var value: UInt64 = 0
        guard notify_get_state(handle,&value) == 0 else { return .unavailable }
        return State(rawValue:value) ?? .unavailable
    }

    public func stop(_ state: State) {
        guard state != .active else { return }
        notify_set_state(handle,state.rawValue)
    }
}

public enum AskPass {
    // bin/brew rebuilds the environment, forwarding SUDO_ASKPASS and HOMEBREW_*.
    // Only non-password metadata for this invocation belongs here.
    public static let session = "HOMEBREW_STEIN_ASKPASS_SESSION"
    public static let parent = "HOMEBREW_STEIN_ASKPASS_PARENT"
    public static let package = "HOMEBREW_STEIN_ASKPASS_ITEM"
    public static let language = "HOMEBREW_STEIN_ASKPASS_LANGUAGE"
    public static let identifier = "app.stein.Stein.askpass"
    // Strip stale variables from both generations before starting any brew command.
    public static let keys = [session,parent,package,language,"SUDO_ASKPASS",
                              "STEIN_ASKPASS_SESSION","STEIN_ASKPASS_PARENT","STEIN_ASKPASS_ITEM"]

    public static func path(of pid: pid_t) -> String? {
        var buffer = [CChar](repeating:0,count:4096)
        guard pid > 0, proc_pidpath(pid,&buffer,4096) > 0 else { return nil }
        return String(cString:buffer)
    }

    public static func isDescendant(_ child: pid_t, of owner: pid_t) -> Bool {
        guard owner > 1, child > 1, child != owner else { return false }
        var cursor = child
        for _ in 0..<64 {
            var data = kinfo_proc()
            var size = MemoryLayout<kinfo_proc>.stride
            var query: [Int32] = [CTL_KERN,KERN_PROC,KERN_PROC_PID,cursor]
            guard sysctl(&query,4,&data,&size,nil,0) == 0, size == MemoryLayout<kinfo_proc>.stride,
                  data.kp_proc.p_pid == cursor else { return false }
            cursor = data.kp_eproc.e_ppid
            if cursor == owner { return true }
            if cursor <= 1 { return false }
        }
        return false
    }

    public static func helperURL(forHostExecutable main: URL) -> URL {
        main.deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Helpers/SteinAskPass.app/Contents/MacOS/SteinAskPass")
    }

    public static func bundledTool() -> String? {
        guard ProcessInfo.processInfo.environment["HOMEBREW_NO_SUDO"] == nil,
              Bundle.main.bundleIdentifier == "app.stein.Stein",
              let main = Bundle.main.executableURL,
              main.lastPathComponent == "Stein", main.resolvingSymlinksInPath().path == path(of:getpid())
        else { return nil }
        let tool = helperURL(forHostExecutable:main)
        guard tool.path == tool.resolvingSymlinksInPath().path,
              FileManager.default.isExecutableFile(atPath:tool.path) else { return nil }
        return tool.path
    }

    public static func validateTool(_ path: String) -> Bool {
        guard path == bundledTool() else { return false }
        // Check the nested code and its seal in the running application's bundle.
        var host: SecCode?
        var container: SecStaticCode?
        var child: SecStaticCode?
        var rule: SecRequirement?
        let flags = SecCSFlags(rawValue:kSecCSStrictValidate | kSecCSCheckNestedCode)
        return SecCodeCopySelf([], &host) == errSecSuccess
            && host.map { SecCodeCopyStaticCode($0,[],&container) } == errSecSuccess
            && container.map { SecStaticCodeCheckValidity($0,flags,nil) } == errSecSuccess
            && SecStaticCodeCreateWithPath(URL(fileURLWithPath:path) as CFURL,[],&child) == errSecSuccess
            && SecRequirementCreateWithString(("identifier \"" + identifier + "\"") as CFString,[],&rule) == errSecSuccess
            && rule != nil && child.map { SecStaticCodeCheckValidity($0,flags,rule) } == errSecSuccess
    }

    public static func validName(_ name: String) -> Bool {
        !name.isEmpty && name.utf8.count <= 255 && !name.hasPrefix("-") &&
            name.utf8.allSatisfy { (48...57).contains($0) || (65...90).contains($0)
                || (97...122).contains($0) || "+_@.-/".utf8.contains($0) }
    }

    public static func warning(chinese: Bool) -> String {
        chinese ? "使用者取消授權時，Homebrew 可能已經開始移除舊版或安裝相依套件。"
                : "If you cancel authorization, Homebrew may already have started removing the previous version or installing dependencies."
    }
}
