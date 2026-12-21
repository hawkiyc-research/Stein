import AppKit
import SwiftUI
import SteinBridge
import SteinCore
import SteinPermissions

if CommandLine.arguments.dropFirst().first == STEIN_PERMISSION_PROBE {
    _exit(stein_permission_child())
}
guard Channel.invited else { exit(0) }

@MainActor final class Updater: NSObject, NSApplicationDelegate {
    private var window: NSWindow?
    private var busy = false
    private var lock: HandoffLock?

    private func trace(_ text: String) {
        #if STEIN_LAB
        guard let root = try? Inventory.locate().prefix.deletingLastPathComponent() else { return }
        let url = root.appendingPathComponent("updater-\(getpid()).log")
        let content = "PID \(getpid()) version \(Bundle.main.infoDictionary!["CFBundleShortVersionString"]!) " + text
        if (try? String(contentsOf:url,encoding:.utf8)) != content {
            try? content.write(to:url,atomically:true,encoding:.utf8)
        }
        #endif
    }
    func applicationDidFinishLaunching(_ notification: Notification) {
        trace("starting")
        Task {
            do {
                let pair = try await Pair.load(host:.updater)
                let link = try Channel.join(pair,from:.application)
                do {
                    switch try await link.receive() {
                    case .probe(let request):
                        do { try await serve(link, first:request) }
                        catch {
                            // The foreground reader shuts down the socket when leaving the page.
                            // A probe session can only report status. It never enters a handoff.
                            trace("permission session ended")
                        }
                    case .prepare(let transfer): try await takeOver(pair,link,transfer)
                    default: throw Pair.invalid
                    }
                } catch {
                    trace(error.localizedDescription)
                    if busy { failure(error) }
                    else { try? await link.send(.failed(error.localizedDescription)) }
                }
            } catch {
                trace(error.localizedDescription)
                // A missing, stale or unverifiable invitation never authorizes work.
            }
            busy = false
            NSApp.terminate(nil)
        }
    }

    func applicationShouldTerminate(_ sender:NSApplication) -> NSApplication.TerminateReply {
        busy ? .terminateCancel : .terminateNow
    }

    private func serve(_ link: Channel, first: Bool) async throws {
        var request = first
        while true {
            let value = await Management.read()
            if request && value == .undetermined {
                let submitted = stein_request_app_management()
                #if STEIN_LAB
                if let root = try? Inventory.locate().prefix.deletingLastPathComponent() {
                    try? String(submitted).write(to:root.appendingPathComponent("updater-request.log"),atomically:true,encoding:.utf8)
                }
                #endif
            }
            trace("permission " + String(describing:value))
            try await link.send(.status(value))
            guard case .probe(let next) = try await link.receive(timeout:15000) else { throw Pair.invalid }
            request = next
        }
    }

    private func takeOver(_ pair: Pair, _ link: Channel, _ job: Transfer) async throws {
        (job.chinese ? Language.traditionalChinese : .english).apply()
        let change = job.change
        guard change.item == (try pair.inventory.component(.application)),
              job.batch.states[change.id] == .working, job.batch.updates[change.id] == change,
              job.candidates.contains(change),
              pair.matches(.application,pid:link.pid) else { throw Pair.invalid }
        lock = try HandoffLock()
        try await pair.checkCopies()
        try await requirePermission()
        trace("ready")
        try await link.send(.ready)
        guard case .commit = try await link.receive(), pair.matches(.application,pid:link.pid) else { throw Pair.invalid }
        busy = true
        show(tr("正在等待 Stein 結束","Waiting for Stein to quit"),job:job)
        try await link.send(.received)
        try await Pair.waitForExit(pid:link.pid,component:.application,timeout:Policy.quitTimeout)
        var result = job.batch
        do {
            show(tr("正在更新 Stein","Updating Stein"),job:job)
            try await requirePermission()
            let brew = Homebrew(inventory:pair.inventory)
            try await brew.replace(change,by:.updater) {
                try Pair.requireIdle(.application)
                guard pair.matches(.updater,pid:getpid()), pair.app.stillInstalled() else { throw Pair.invalid }
            }
            result.record(change,.verified)
        } catch {
            result.record(change,.failed(error.localizedDescription))
        }
        trace("Stein " + String(describing:result.states[change.id]))
        let replacement = try await Pair.load(host:.updater)
        guard replacement.updater == pair.updater,
              (replacement.app.version == change.target && replacement.app.team == pair.app.team) ||
                (replacement.app == pair.app && result.states[change.id]?.failure != nil) else { throw Pair.invalid }
        try Pair.requireIdle(.application)
        show(tr("正在重新啟動 Stein","Reopening Stein"),job:job)
        guard let returned = try await reopen(replacement,pending:result.pendingReopens.count) else { return }
        try await returned.send(.result(Transfer(batch:result,candidates:job.candidates,change:change)))
        guard case .received = try await returned.receive() else { throw Pair.invalid }
        trace("Stein " + replacement.app.version + " acknowledged PID " + String(returned.pid))
    }

    // A first launch can be blocked even after Homebrew installed the correct bytes.
    // Keep the batch in memory while the user reviews macOS, never rerun the upgrade.
    private func reopen(_ pair: Pair, pending: Int) async throws -> Channel? {
        let name = SteinComponent.application.displayName
        while true {
            try Pair.requireIdle(.application)
            guard pair.app.stillInstalled(), pair.matches(.updater,pid:getpid()) else { throw Pair.invalid }
            do { return try await Channel.launch(pair,to:.application) }
            catch {
                guard Pair.processes(.application).isEmpty else { throw error }
                let alert = NSAlert()
                alert.messageText = tr("未能重新開啟 \(name)","Could not reopen \(name)")
                alert.informativeText = error.localizedDescription + "\n\n" +
                    tr("請檢查「系統設定 → 隱私權與安全性」是否阻擋啟動。「重試開啟」只會重開程式，不會再執行更新。",
                       "Check System Settings → Privacy & Security for a blocked launch. Retry Opening only launches the app. It does not repeat the update.")
                if pending > 0 {
                    alert.informativeText += "\n" + tr("若現在結束，請手動重開 \(pending) 個先前關閉的 App。",
                                                        "If you quit now, reopen \(pending) previously closed apps manually.")
                }
                alert.addButton(withTitle:tr("重試開啟","Retry Opening"))
                alert.addButton(withTitle:tr("結束更新工具","Quit Updater"))
                guard alert.runModal() == .alertFirstButtonReturn else { return nil }
            }
        }
    }

    private func requirePermission() async throws {
        guard await Management.read() == .allowed else {
            let name = SteinComponent.updater.displayName
            throw SteinError(tr("請在「App 管理」允許 \(name)，再按「重試失敗項目」。",
                               "Allow \(name) in App Management, then click Retry Failed Items."))
        }
    }

    private func show(_ text: String, job: Transfer) {
        let panel = window ?? NSWindow(contentRect:.init(x:0,y:0,width:510,height:162),
                                       styleMask:[.titled,.miniaturizable], backing:.buffered,defer:false)
        panel.title = "SteinUpdater"
        panel.isReleasedWhenClosed = false
        panel.contentView = NSHostingView(rootView: HStack(spacing:20) {
            Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:80,height:80)
            VStack(alignment:.leading,spacing:12) {
                Text(text).font(.title2.bold()).foregroundStyle(.white)
                Text(job.change.item.version + " → " + job.change.target).monospacedDigit().foregroundStyle(.mint)
                ProgressView().progressViewStyle(.linear).tint(.orange)
            }
        }.padding(26).frame(width:510,height:162).background(Color(red:0.02,green:0.21,blue:0.14)))
        if window == nil {
            window = panel
            NSApp.setActivationPolicy(.regular)
            panel.center()
            panel.makeKeyAndOrderFront(nil)
        }
    }

    private func failure(_ error: Error) {
        let alert = NSAlert()
        alert.messageText = tr("未能完成 Stein 交接","Could not complete the Stein handoff")
        alert.informativeText = error.localizedDescription + "\n" + tr("請確認 Homebrew 安裝狀態並手動重新開啟 Stein。",
                                                                       "Check your Homebrew installation and reopen Stein manually.")
        alert.runModal()
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = Updater()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    withExtendedLifetime(delegate) { app.run() }
}
