import Foundation
import Darwin
import notify

/// A waiting helper announces only its PID under its upgrade's random identifier.
/// The host cannot send text, accept or cancel via this channel.
public final class PromptChannel: Sendable {
    public let id: UUID
    private let waiting: Int32
    private let name: String

    public init?(_ id: UUID) {
        self.id = id
        name = "app.stein.Stein.askpass." + id.uuidString + ".window"
        var task: Int32 = 0
        guard notify_register_check(name,&task) == 0 else { return nil }
        waiting = task
    }
    deinit { notify_cancel(waiting) }

    public var waitingPID: pid_t? {
        var n: UInt64 = 0
        guard notify_get_state(waiting,&n) == 0, let pid = pid_t(exactly:n), pid > 1 else { return nil }
        return pid
    }
    @discardableResult public func announce() -> Bool {
        notify_set_state(waiting,UInt64(getpid())) == 0 && notify_post(name) == 0
    }
    public func withdraw() {
        guard waitingPID == getpid() else { return }
        if notify_set_state(waiting,0) == 0 { notify_post(name) }
    }

    // A notification names a single process in this upgrade and carries no data.
    // Delivery is asynchronous. No command waits for a reply from the main thread.
    public func requestFront(for pid: pid_t) -> Bool {
        guard waitingPID == pid else { return false }
        return notify_post(name + ".front." + String(pid)) == 0
    }

    public func observeFront(_ show: @escaping @MainActor @Sendable () -> Void) -> Observation? {
        Observation(name + ".front." + String(getpid()),changed:show)
    }

    public final class Observation {
        private let handle: Int32
        fileprivate init?(_ name: String, changed: @escaping @MainActor @Sendable () -> Void) {
            var token: Int32 = 0
            guard notify_register_dispatch(name,&token,.main,{ _ in
                MainActor.assumeIsolated { changed() }
            }) == 0 else { return nil }
            handle = token
        }
        deinit { notify_cancel(handle) }
    }
    public func observe(_ changed: @escaping @MainActor @Sendable () -> Void) -> Observation? {
        Observation(name,changed:changed)
    }
}
