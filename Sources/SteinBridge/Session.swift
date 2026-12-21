import AppKit
import SteinCore
import SteinPermissions

extension Pair {
    @MainActor package static func processes(_ component: SteinComponent) -> [NSRunningApplication] {
        NSRunningApplication.runningApplications(withBundleIdentifier:component.identifier).filter { !$0.isTerminated }
    }

    @MainActor package static func requireIdle(_ component: SteinComponent) throws {
        let ids = processes(component).map(\.processIdentifier)
        if !ids.isEmpty { throw conflict(component,ids) }
    }

    private static func conflict(_ component: SteinComponent, _ ids: [pid_t]) -> SteinError {
        let instances = component.displayName + " (PID " + ids.sorted().map(String.init).joined(separator:", ") + ")"
        return SteinError(tr("偵測到另一個執行中的 \(instances)，已停止更新。",
                             "Another instance of \(instances) is running. Update stopped."))
    }

    @MainActor package static func waitForExit(pid: pid_t, component: SteinComponent, timeout: TimeInterval) async throws {
        try await waitForExit(pid:pid,component:component,timeout:timeout,listed:{
            processes(component).map(\.processIdentifier)
        })
    }

    private static func processPresent(_ pid: pid_t) -> Bool {
        // Never probe a process group. Only ESRCH confirms that a PID is gone.
        pid <= 1 || kill(pid,0) == 0 || errno != ESRCH
    }

    // AppKit can still list a process after the kernel has reaped it. Yield to the
    // main run loop and require both views to clear within the original deadline.
    @MainActor static func waitForExit(pid: pid_t, component: SteinComponent, timeout: TimeInterval,
                                       listed: () -> [pid_t], present: (pid_t) -> Bool = processPresent) async throws {
        guard pid > 1 else { throw invalid }
        let deadline = ContinuousClock.now.advanced(by:.seconds(timeout))
        var exited = false
        var clear = false
        while true {
            try Task.checkCancellation()
            let ids = listed()
            // Once reaped, the same PID in a live entry is no longer our peer.
            let others = ids.filter { ($0 != pid || exited) && present($0) }
            if !others.isEmpty { throw conflict(component,others) }
            if !exited { exited = !present(pid) }
            let now = ContinuousClock.now
            guard now < deadline else {
                let name = "\(component.displayName) (PID \(pid))"
                if exited {
                    throw SteinError(tr("\(name) 已結束，但 macOS 的執行清單仍未確認清空，已停止更新。",
                                        "\(name) exited, but the macOS running app list did not clear. Update stopped."))
                }
                throw SteinError(tr("等待 \(name) 結束逾時。","Timed out waiting for \(name) to exit."))
            }
            if exited && ids.isEmpty {
                if clear { return }
                clear = true
            } else {
                clear = false
            }
            try await Task.sleep(until:min(deadline,now.advanced(by:.milliseconds(50))),clock:.continuous)
        }
    }
}

// A Launch Services instance has its own TCC identity. It serves read-only checks
// for this foreground session and exits on EOF. It cannot become an installer.
@MainActor package final class UpdaterProbe {
    private var channel: Channel?
    private var pair: Pair?
    private var session = 0
    // An ad hoc signed replacement may have a new TCC identity at the same path.
    private var requested: ClosedApp?
    private var lastPID: pid_t?
    private var retryAfter = ContinuousClock.now
    package init() {}

    package func sample(mayRequest: Bool) async -> Management? {
        guard Pair.managed else { stop(); return nil }
        guard ContinuousClock.now >= retryAfter else { return .unavailable }
        let generation = session
        do {
            if channel == nil {
                let installed = try await Pair.load(host:.application)
                guard session == generation else { return .unavailable }
                let link = try await Channel.launch(installed,to:.updater)
                lastPID = link.pid
                guard session == generation else { link.finish(); return .unavailable }
                channel = link
                pair = installed
            }
            guard let channel, let pair, pair.matches(.updater,pid:channel.pid) else { throw Pair.invalid }
            let shouldRequest = mayRequest && requested != pair.updater
            try await channel.send(.probe(request:shouldRequest))
            guard case .status(let value) = try await channel.receive(timeout:5000) else { throw Pair.invalid }
            guard generation == session else { return .unavailable }
            if shouldRequest && value == .undetermined { requested = pair.updater }
            if value == .allowed { requested = nil }
            return value
        } catch {
            #if STEIN_LAB
            if generation == session, let root = try? Inventory.locate().prefix.deletingLastPathComponent() {
                try? String(describing:error).write(to:root.appendingPathComponent("probe-error.log"),atomically:true,encoding:.utf8)
            }
            #endif
            if generation == session {
                stop()
                retryAfter = .now.advanced(by:.seconds(3))
            }
            return .unavailable
        }
    }

    package func stop() {
        session += 1
        channel?.finish()
        channel = nil
        pair = nil
    }

    package func drain() async throws {
        stop()
        if let pid = lastPID {
            try await Pair.waitForExit(pid:pid,component:.updater,timeout:6)
            lastPID = nil
        }
    }
}
