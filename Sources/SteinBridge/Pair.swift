import AppKit
import CoreServices
import SteinCore
import SteinPermissions
import SteinAuthorization

package struct Pair: Sendable {
    package let app, updater: ClosedApp
    package let inventory: Inventory

    package static var invalid: SteinError {
        SteinError(tr("無法確認 Stein 及 SteinUpdater 的安裝位置、簽章或版本。請結束程式後用 Homebrew 檢查安裝。",
                      "Could not verify the locations, signatures or versions of Stein and SteinUpdater. Quit and check the Homebrew installation."))
    }

    package static var managed: Bool {
        guard let inventory = try? Inventory.locate() else { return false }
        return FileManager.default.fileExists(atPath:inventory.prefix.appendingPathComponent("Caskroom/stein").path)
    }

    package static func installed(_ inventory: Inventory, _ component: SteinComponent) throws -> ClosedApp {
        let item = try inventory.component(component)
        let bundleName = component.displayName + ".app"
        let paths = item.paths.filter { $0.hasSuffix(".app") }
        guard paths.count == 1, let path = paths.first, path.hasSuffix("/" + bundleName),
              let code = ClosedApp.read(at:path,verify:true), code.identifier == component.identifier,
              code.signingID == component.identifier, code.executable == path + "/Contents/MacOS/" + component.name,
              code.version == item.version else { throw invalid }
        if component == .updater {
            guard path == inventory.prefix.appendingPathComponent("libexec/stein/" + bundleName).resolvingSymlinksInPath().path else { throw invalid }
        }
        return code
    }

    package static func load(host: SteinComponent) async throws -> Pair {
        try await Task.detached(priority:.userInitiated) {
            #if STEIN_LAB
            #if STEIN_LAB_FIRST
            let build = "101"
            #elseif STEIN_LAB_MIDDLE
            let build = "102"
            #else
            let build = "103"
            #endif
            guard Bundle.main.object(forInfoDictionaryKey:"CFBundleVersion") as? String == build else { throw invalid }
            #endif
            let inventory = try Inventory.locate()
            async let primary = installed(inventory,.application)
            async let helper = installed(inventory,.updater)
            let pair = try await Pair(app:primary,updater:helper,inventory:inventory)
            guard pair.matches(host,pid:getpid()), pair.app.team == pair.updater.team,
                  let pin = Bundle.main.object(forInfoDictionaryKey:"SteinSignerSHA256") as? String,
                  HandoffPolicy.accepts(pair.app, pin:pin), HandoffPolicy.accepts(pair.updater, pin:pin)
            else { throw invalid }
            return pair
        }.value
    }

    package func matches(_ component: SteinComponent, pid: pid_t) -> Bool {
        let code = component == .application ? app : updater
        guard let path = AskPass.path(of:pid) else { return false }
        return URL(fileURLWithPath:path).resolvingSymlinksInPath().path == code.executable
            && code.isRunningCode(pid) && code.stillInstalled()
    }

    @MainActor package func checkCopies() async throws {
        let items = try SteinComponent.allCases.map { try inventory.component($0) }
        var running = [String:[URL]]()
        for process in NSWorkspace.shared.runningApplications where !process.isTerminated {
            if let id = process.bundleIdentifier, let url = process.bundleURL { running[id,default:[]].append(url) }
        }
        let conflicts = try await Installations.conflicts(in:items,running:running) {
            NSWorkspace.shared.urlsForApplications(withBundleIdentifier:$0)
        }
        guard conflicts.isEmpty else { throw SteinError(conflicts.values.sorted().joined(separator:"\n")) }
    }
}

package enum Management: Int32, Sendable, Codable {
    case checking = -2, unavailable = -1, allowed = 0, denied = 1, undetermined = 2
    package init(result: Int32) { self = Self(rawValue:result) ?? .unavailable }
    // Settings resolves TCC entries through Launch Services. Register only the
    // running bundle, then confirm that its identifier maps to this installation.
    @MainActor private static var registered = false
    @MainActor private static func ensureRegistration() -> Bool {
        guard !registered else { return true }
        let bundle = Bundle.main
        guard let id = bundle.bundleIdentifier, SteinComponent.allCases.contains(where:{ $0.identifier == id }),
              bundle.bundleURL.pathExtension == "app" else { return false }
        let path = bundle.bundleURL.resolvingSymlinksInPath().path
        func found() -> Bool {
            NSWorkspace.shared.urlForApplication(withBundleIdentifier:id)?.resolvingSymlinksInPath().path == path
        }
        if !found() {
            guard LSRegisterURL(bundle.bundleURL as CFURL,true) == noErr, found() else { return false }
        }
        registered = true
        return true
    }

    @MainActor package static func read() async -> Self {
        guard ensureRegistration() else { return .unavailable }
        return await readChild()
    }

    private static func readChild() async -> Self {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos:.utility).async {
                continuation.resume(returning:Self(result:stein_read_app_management()))
            }
        }
    }
}

// The updater holds this lock from the handshake until the replacement acknowledges launch.
package final class HandoffLock {
    private let fd: Int32
    package init(root: URL = FileManager.default.temporaryDirectory) throws {
        let path = root.appendingPathComponent(SteinComponent.application.identifier + ".handoff.lock").path
        let handle = open(path,O_CREAT | O_RDWR | O_CLOEXEC | O_NOFOLLOW,0o600)
        guard handle >= 0 else { throw Pair.invalid }
        guard flock(handle,LOCK_EX | LOCK_NB) == 0 else {
            close(handle)
            throw SteinError(tr("Stein 正在交接更新。","A Stein update is already in progress."))
        }
        fd = handle
    }
    deinit { close(fd) }
}
