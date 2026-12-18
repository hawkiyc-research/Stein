import AppKit
import SteinCore
import SteinAuthorization

/// Stein only tracks which update is waiting. The helper owns its Dock tile,
/// window, input field and the sole connection back to sudo.
@MainActor final class AuthorizationWindows {
    private weak var owner: Controller?
    private var channel: PromptChannel?
    private var observation: PromptChannel.Observation?
    private var update: Update?
    private var brewPID: pid_t = 0
    private let verify: (pid_t,pid_t) -> Bool
    private let bringForward: @MainActor (pid_t, PromptChannel) -> Bool

    init(verify: @escaping (pid_t,pid_t) -> Bool = { pid, brew in
        guard let path = AskPass.bundledTool(), AskPass.path(of:pid) == path else { return false }
        return AskPass.isDescendant(pid,of:brew) && AskPass.isDescendant(brew,of:getpid())
    }, bringForward: @escaping @MainActor (pid_t, PromptChannel) -> Bool = { pid, channel in
        guard let helper = NSRunningApplication(processIdentifier:pid), !helper.isTerminated,
              helper.bundleIdentifier == AskPass.identifier, let path = AskPass.bundledTool(),
              helper.executableURL?.path == path else { return false }
        NSApp.yieldActivation(to:helper)
        if helper.isHidden { helper.unhide() }
        let requested = channel.requestFront(for:pid)
        return helper.activate(options:[.activateAllWindows]) || requested
    }) {
        self.verify = verify
        self.bringForward = bringForward
    }

    func handle(_ event: AuthorizationEvent, on controller: Controller) {
        switch event {
        case .started(let session,let argument,let kind,let pid):
            finish()
            guard controller.updating, controller.screen == .progress, pid > 1,
                  let item = controller.batch.order.compactMap({ controller.batch.updates[$0] }).first(where:{
                      $0.item.kind == kind && $0.item.argument == argument && controller.batch.states[$0.id] == .working
                  }) else { return }
            owner = controller
            channel = session
            brewPID = pid
            update = item
            observation = session.observe { [weak self, id = session.id] in
                guard let self, self.channel?.id == id else { return }
                self.changed()
            }
            // A helper can announce itself before this observer is registered.
            changed()
        case .finished(let id):
            if id == channel?.id { finish() }
        }
    }

    private var waitingHelper: pid_t? {
        guard let pid = channel?.waitingPID, let owner, let update,
              owner.updating, owner.screen == .progress, owner.batch.states[update.id] == .working,
              verify(pid,brewPID) else { return nil }
        return pid
    }

    private func changed() {
        owner?.pendingAuthorization = waitingHelper == nil ? nil : update?.id
    }

    // Never start another helper. Only an explicit click can switch to another Space.
    @discardableResult func reveal(automatic: Bool = false) -> Bool {
        guard let channel, let pid = waitingHelper, let update, owner?.pendingAuthorization == update.id else { return false }
        if automatic {
            guard NSApp.isActive,
                  let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly,.excludeDesktopElements],
                                                           kCGNullWindowID) as? [[String:Any]],
                  windows.contains(where: {
                      $0[kCGWindowOwnerPID as String] as? Int32 == pid &&
                      $0[kCGWindowLayer as String] as? Int == 0
                  }) else { return false }
        }
        return bringForward(pid,channel)
    }

    func finish() {
        observation = nil
        owner?.pendingAuthorization = nil
        owner = nil
        update = nil
        channel = nil
        brewPID = 0
    }
}
