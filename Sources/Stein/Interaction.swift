import AppKit
import SwiftUI
import SteinCore
import Darwin

@MainActor enum SteinWindow {
    static func make(size: CGSize, resize: Bool = false) -> NSWindow {
        var style: NSWindow.StyleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
        if resize { style.insert(.resizable) }
        let bounds = NSScreen.main?.visibleFrame ?? NSRect(x:0,y:0,width:1200,height:800)
        let target = NSSize(width:min(size.width,bounds.width-28), height:min(size.height,bounds.height-28))
        let window = NSWindow(contentRect:NSRect(origin: .zero,size:target),styleMask:style,backing:.buffered,defer:false)
        window.title = "Stein"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.backgroundColor = NSColor(srgbRed:0.02,green:0.21,blue:0.14,alpha:1)
        window.isReleasedWhenClosed = false
        window.isMovableByWindowBackground = false
        window.tabbingMode = .disallowed
        window.collectionBehavior.insert(.moveToActiveSpace)
        if resize {
            window.contentMinSize = CGSize(width:min(target.width,635),height:min(target.height,410))
        }
        return window
    }
}

@MainActor final class PromptWindow: NSObject, NSWindowDelegate {
    let window: NSWindow
    var finish: ((Bool) -> Void)?
    init(title: String, message: String, detail: String, negative: String, positive: String, offset: Int) {
        window = SteinWindow.make(size:CGSize(width:585,height:detail.count > 115 ? 418 : 337))
        super.init()
        window.level = .floating
        window.standardWindowButton(.miniaturizeButton)?.isEnabled = false
        window.delegate = self
        window.contentView = NSHostingView(rootView: PromptView(title:title, message:message, detail:detail,
            negative:negative,positive:positive,reply:{ [weak self] in self?.resolve($0) }))
        window.center()
        let shift = CGFloat(offset % 5) * 20
        window.setFrameOrigin(NSPoint(x:window.frame.minX + shift, y:window.frame.minY - shift))
    }
    func resolve(_ choice: Bool) {
        guard let finish else { return }
        self.finish = nil
        window.orderOut(nil)
        window.delegate = nil
        finish(choice)
    }
    func windowShouldClose(_ sender: NSWindow) -> Bool { resolve(false); return false }
}

enum ProcessTable {
    // Only executable paths are needed. Do not collect command-line arguments.
    private static func scan(_ visit: (pid_t,String) -> Void) throws {
        let count = proc_listallpids(nil, 0)
        guard count > 0 else { throw SteinError(tr("無法讀取執行狀態","Cannot inspect running processes")) }
        var pids = [pid_t](repeating:0,count:Int(count) + 512)
        let bytes = Int32(pids.count * MemoryLayout<pid_t>.stride)
        let read = proc_listallpids(&pids,bytes)
        guard read > 0, read < pids.count else { throw SteinError(tr("無法確認執行狀態","Incomplete process snapshot")) }
        var buffer = [CChar](repeating:0,count:4096)
        var seenSelf = false
        for pid in pids.prefix(Int(read)) where pid > 0 {
            guard proc_pidpath(pid,&buffer,4096) > 0 else { continue }
            if pid == getpid() { seenSelf = true }
            let path = String(cString:buffer)
            if path.hasPrefix("/System/") || path.hasPrefix("/usr/lib/") { continue }
            // Darwin may report /private/var where Foundation returns /var for the same file.
            // Resolve private paths the same way as the inventory and NSRunningApplication.
            let comparable = path.hasPrefix("/private/")
                ? URL(fileURLWithPath:path).resolvingSymlinksInPath().path : path
            visit(pid,comparable)
        }
        guard seenSelf else { throw SteinError(tr("無法查核程式路徑","Cannot verify executable paths")) }
    }
    static func singleOwner(_ instance: AppInstance) throws -> Bool {
        var owners = Set<pid_t>()
        try scan { pid,path in
            if path == instance.executable { owners.insert(pid) }
        }
        return owners == [instance.pid]
    }
    static func snapshot(_ items: [Item]) throws -> [String: Set<String>] {
        var hits = [String: Set<String>]()
        try scan { _,path in
            for item in items {
                if item.paths.contains(where: { path == $0 || path.hasPrefix($0 + "/") }) {
                    hits[item.id,default:[]].insert((path as NSString).lastPathComponent)
                }
            }
        }
        return hits
    }
}

@MainActor extension Controller: Interaction {
    func ask(title: String, message: String, detail: String, negative: String, positive: String) async -> Bool {
        await withCheckedContinuation { answer in
            enqueue(title:title, message:message, detail:detail, negative:negative, positive:positive) {
                answer.resume(returning:$0)
            }
        }
    }
    @discardableResult private func enqueue(title: String, message: String, detail: String, negative: String,
                         positive: String, reply: @escaping (Bool) -> Void) -> PromptWindow {
        activate()
        let prompt = PromptWindow(title:title,message:message,detail:detail,negative:negative,positive:positive,offset:prompts.count)
        prompts.append(prompt)
        prompt.finish = { [weak self, weak prompt] value in
            self?.prompts.removeAll { $0 === prompt }
            self?.prompts.last?.window.makeKeyAndOrderFront(nil)
            reply(value)
        }
        prompt.window.makeKeyAndOrderFront(nil)
        return prompt
    }
    func allow(_ dependency: Update, for roots: [Update]) async -> Bool {
        let dep = dependency.item
        let versions = (dep.version.isEmpty ? tr("尚未安裝","Not installed") : dep.version) + " → " +
            (dependency.target.isEmpty ? tr("新安裝","New installation") : dependency.target)
        let list = roots.map(\.item.name).joined(separator:", ")
        return await ask(title:tr("未監控的相依套件","Unmonitored dependency"),
            message:"\(dep.name)   \(versions)",
            detail:tr("更新 \(list) 需要一併更新 \(dep.name)。\n同意僅限本次。略過後，將在下一版本時提醒。","Updating \(list) also requires \(dep.name).\nApproval applies only to this batch. Skipping defers until a new version."),
            negative:tr("略過此更新","Skip Update"), positive:tr("同意升級","Allow Upgrade"))
    }
    func choices(for items: [Item], needed: @escaping @MainActor (Set<String>) -> Set<String>) async -> [String: ExitChoice] {
        var answers = [String: ExitChoice]()
        var declined = Set<String>()
        var approved = [String:AppInstance]()
        for item in items {
            switch sessions(item) {
            case .none: break
            case .single(let app): approved[item.id] = app
            case .ambiguous:
                answers[item.id] = .keepSessions
                declined.insert(item.id)
            }
        }
        let cap = 5
        for start in stride(from:0,to:items.count,by:cap) {
            let active = needed(declined)
            let slice = items[start..<min(items.count,start+cap)].filter { active.contains($0.id) }
            guard !slice.isEmpty else { continue }
            let replies: [String: ExitChoice] = await withCheckedContinuation { continuation in
                var pending = [String: ExitChoice]()
                var windows = [String: PromptWindow]()
                for item in slice {
                    let original = approved[item.id]
                    windows[item.id] = enqueue(title:tr("程式正在執行","App in use"),
                        message:tr("要關閉 \(item.name) 嗎？","Quit \(item.name)?"),
                        detail: quitMessage(item, hasOwner:original != nil),
                        negative:tr("稍後提醒","Remind Me Later"),
                        positive:original == nil ? tr("重新檢查","Check Again") : tr("關閉 App","Quit App")) { answer in
                        windows[item.id] = nil
                        pending[item.id] = answer ? .quit(original) : .later
                        if windows.isEmpty {
                            if !answer { declined.insert(item.id) }
                            continuation.resume(returning:pending)
                        } else if !answer {
                            declined.insert(item.id)
                            // Dropped plans cannot justify any further quit requests.
                            let keep = needed(declined)
                            let withdrawn = windows.filter { !keep.contains($0.key) }
                            for window in withdrawn.values { window.resolve(false) }
                        }
                    }
                }
            }
            answers.merge(replies) { _, last in last }
        }
        return answers
    }

    private func matches(_ app: NSRunningApplication, item: Item) -> Bool {
        guard !app.isTerminated, app.processIdentifier != getpid() else { return false }
        if let path = app.bundleURL?.resolvingSymlinksInPath().path,
           item.paths.contains(where: { path == $0 || path.hasPrefix($0 + "/") }) { return true }
        if let id = app.bundleIdentifier, item.bundleIDs.contains(id) { return true }
        return false
    }
    func installationConflicts(in items: [Item]) async throws -> [String:String] {
        guard items.contains(where:{ $0.paths.contains { $0.hasSuffix(".app") } }) else { return [:] }
        var running = [String:[URL]]()
        for app in NSWorkspace.shared.runningApplications where !app.isTerminated {
            if let id = app.bundleIdentifier, let url = app.bundleURL { running[id,default:[]].append(url) }
        }
        return try await Installations.conflicts(in:items,running:running) {
            NSWorkspace.shared.urlsForApplications(withBundleIdentifier:$0)
        }
    }

    func running(in installed: [Item]) async throws -> Set<String> {
        let busy = try await Task.detached(priority:.utility) { Set(try ProcessTable.snapshot(installed).keys) }.value
        let apps = NSWorkspace.shared.runningApplications
        return busy.union(installed.compactMap { item in
            apps.contains(where:{ matches($0,item:item) }) ? item.id : nil
        })
    }
    private func remaining(_ item: Item) async throws -> Set<String> {
        var names = try await Task.detached(priority:.utility) { try ProcessTable.snapshot([item])[item.id] ?? [] }.value
        for app in NSWorkspace.shared.runningApplications where matches(app,item:item) {
            names.insert(app.executableURL?.lastPathComponent ?? app.localizedName ?? item.name)
        }
        return names
    }

    private func sessions(_ item: Item) -> AppSessions {
        let apps = NSWorkspace.shared.runningApplications.filter { matches($0,item:item) }.map { app in
            AppInstance(pid:app.processIdentifier,started:app.launchDate,
                        path:app.bundleURL?.resolvingSymlinksInPath().path ?? "",
                        identifier:app.bundleIdentifier ?? "",
                        executable:app.executableURL?.resolvingSymlinksInPath().path ?? "")
        }
        return AppSessions.classify(apps,item:item)
    }

    private func quitMessage(_ item: Item, hasOwner: Bool) -> String {
        if !hasOwner {
            return tr("只偵測到背景程序。請自行正常結束後再繼續，Stein 不會強制停止或重跑命令。",
                      "Only background processes were found. Stop them normally before continuing. Stein never kills them or replays commands.")
        }
        if DesktopStop.handles(item) {
            return tr("停止 Docker Desktop 會中斷本機容器。更新後會重開 Desktop，容器是否重啟取決於其設定。仍有工作時請選「稍後提醒」。",
                      "Stopping Docker Desktop interrupts local containers. Stein reopens Desktop, but containers follow their own restart policies. Choose Remind Me Later for active work.")
        }
        return tr("請先儲存所有視窗的工作並確認連線可中斷。Stein 最多等 60 秒，不會強制關閉。重開後，分頁、專案與連線由 App 自行還原。",
                  "Save all windows and check active connections. Stein waits 60 seconds without forcing a quit. The app controls which tabs, projects and connections return when reopened.")
    }

    func quit(_ item: Item, approved: AppInstance?) async -> ExitOutcome {
        let current = sessions(item)
        if current == .none {
            guard let active = try? await remaining(item) else { return .refused }
            return active.isEmpty ? .stopped : .remaining(active,timedOut:false)
        }
        guard let approved, current == .single(approved) else { return .keepSessions }
        let original = await Task.detached(priority:.utility) { ClosedApp.capture(approved) }.value
        guard let original else {
            return .blocked(tr("無法確認原 App 的身分或簽章，請自行退出後再重試。",
                               "Could not identify the original app or its signature. Quit it manually and retry."))
        }
        var desktop: Process?
        if DesktopStop.handles(item) {
            let root = URL(fileURLWithPath:approved.path)
            guard let binary = await Task.detached(priority:.utility, operation:{
                      DesktopStop.executable(in:root)
                  }).value else {
                return .blocked(tr("無法驗證 Docker Desktop 的停止工具，請手動正常退出。",
                                   "Could not verify the Docker Desktop stop tool. Quit Desktop manually."))
            }
            desktop = DesktopStop.process(for:binary)
        }
        guard (try? await Task.detached(priority:.utility,operation:{
            try ProcessTable.singleOwner(approved)
        }).value) == true, sessions(item) == .single(approved),
              let parent = NSRunningApplication(processIdentifier:approved.pid), !parent.isTerminated else {
            return .keepSessions
        }
        // The command and the final process check share one deadline.
        let limit = ContinuousClock.now.advanced(by:.seconds(Policy.quitTimeout))
        if let desktop {
            do { try desktop.run() } catch { return .refused }
        } else if !parent.terminate() {
            return parent.isTerminated ? .stopped : .refused
        }
        while ContinuousClock.now < limit {
            if let desktop, !desktop.isRunning, desktop.terminationStatus != 0 {
                return .blocked(tr("Docker Desktop 未能正常停止。請檢查容器與背景程序後再試。",
                                   "Docker Desktop could not stop normally. Check containers and background processes before retrying."))
            }
            if desktop?.isRunning != true, parent.isTerminated {
                guard let active = try? await remaining(item) else { return .refused }
                if active.isEmpty { return .closed(original) }
            }
            do { try await Task.sleep(for:.milliseconds(250)) }
            catch { return .refused }
        }
        return .remaining((try? await remaining(item)) ?? [],timedOut:true)
    }

    func reopen(_ requests: [ReopenRequest]) async -> [String:String] {
        var warnings = [String:String]()
        let checked: [ClosedApp?]
        do { checked = try await ReopenRequest.validate(requests) }
        catch {
            for request in requests {
                warnings[request.item.id] = tr("重開前的檢查中斷，請手動開啟。","Validation was interrupted. Reopen manually.")
            }
            return warnings
        }
        var launched = Set<String>()
        for (request, candidate) in zip(requests, checked) {
            let item = request.item
            let key = item.id
            guard !launched.contains(request.original.path) else { continue }
            guard let candidate, await Task.detached(priority:.utility,operation:{ candidate.stillInstalled() }).value else {
                warnings[key] = request.upgraded
                    ? tr("已更新，但無法驗證新版 App 的完整性或開發者，未自動重開。",
                         "Updated, but the new app or its publisher could not be verified. Not reopened.")
                    : tr("無法確認原版 App 仍完整，未自動重開。請檢查安裝狀態。",
                         "The original app could not be verified. Check the installation before reopening.")
                continue
            }
            let active = try? await remaining(item)
            switch LaunchDecision.decide(candidate,sessions:sessions(item),idle:active?.isEmpty == true) {
            case .open: break
            case .alreadyRunning: continue
            case .uncertain:
                warnings[key] = tr("無法排除其他執行中的實例或背景程序，未重複啟動。",
                                   "Another instance or background process may be running. No additional launch was requested.")
                continue
            }
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = false
            configuration.addsToRecentItems = false
            configuration.createsNewApplicationInstance = false
            configuration.allowsRunningApplicationSubstitution = false
            configuration.promptsUserIfNeeded = false
            launched.insert(candidate.path)
            do {
                let app = try await NSWorkspace.shared.openApplication(at:URL(fileURLWithPath:candidate.path),
                                                                      configuration:configuration)
                guard app.bundleURL?.resolvingSymlinksInPath().path == candidate.path,
                      app.bundleIdentifier == candidate.identifier, !app.isTerminated else {
                    throw SteinError("Launch was not confirmed")
                }
            } catch {
                warnings[key] = tr("未能確認 App 已重開，請手動開啟。","Relaunch was not confirmed. Open the app manually.")
            }
        }
        return warnings
    }
}
