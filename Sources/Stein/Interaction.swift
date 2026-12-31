import SteinLocalization
import AppKit
import SwiftUI
import SteinCore
import Darwin
import OSLog

@MainActor enum SteinWindow {
    static func make(size: CGSize, resize: Bool = false) -> NSWindow {
        var style: NSWindow.StyleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
        if resize { style.insert(.resizable) }
        let bounds = NSScreen.main?.visibleFrame ?? NSRect(x:0,y:0,width:1200,height:800)
        let target = NSSize(width:min(size.width,bounds.width-28), height:min(size.height,bounds.height-28))
        let window = NSWindow(contentRect:NSRect(origin: .zero,size:target),styleMask:style,backing:.buffered,defer:false)
        window.title = Bundle.main.object(forInfoDictionaryKey:"CFBundleDisplayName") as? String ?? "Stein"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.backgroundColor = NSColor(srgbRed:0.02,green:0.21,blue:0.14,alpha:1)
        window.isReleasedWhenClosed = false
        window.isMovableByWindowBackground = false
        window.tabbingMode = .disallowed
        // One managed window stays in the Space in which AppKit first orders it.
        window.collectionBehavior = [.managed, .participatesInCycle]
        if resize {
            window.contentMinSize = CGSize(width:min(target.width,635),height:min(target.height,410))
        }
        return window
    }

    // Changing a page must not allocate another window in the user's current Space.
    static func resize(_ window: NSWindow, to size: CGSize, resizable: Bool) {
        let frame = window.frame
        let bounds = window.screen?.visibleFrame ?? frame
        let target = NSSize(width:min(size.width,bounds.width-28),height:min(size.height,bounds.height-28))
        window.contentMinSize = .zero
        if resizable { window.styleMask.insert(.resizable) }
        else { window.styleMask.remove(.resizable) }
        let rect = window.frameRect(forContentRect:NSRect(origin:.zero,size:target))
        let origin = NSPoint(x:max(bounds.minX,min(bounds.maxX-rect.width,frame.midX-rect.width/2)),
                             y:max(bounds.minY,min(bounds.maxY-rect.height,frame.midY-rect.height/2)))
        window.setFrame(NSRect(origin:origin,size:rect.size),display:true)
        if resizable { window.contentMinSize = NSSize(width:min(target.width,635),height:min(target.height,410)) }
    }
}

struct PromptText {
    let title, message, detail, negative, positive: String
}

@MainActor final class PromptWindow: NSObject, NSWindowDelegate {
    let window: NSWindow
    var finish: ((Bool) -> Void)?
    private let text: () -> PromptText

    init(offset: Int, text: @escaping () -> PromptText) {
        self.text = text
        let initial = text()
        window = SteinWindow.make(size:CGSize(width:585,height:initial.detail.count > 115 ? 418 : 337))
        super.init()
        window.level = .floating
        window.standardWindowButton(.miniaturizeButton)?.isEnabled = false
        window.delegate = self
        render(initial)
        window.center()
        let shift = CGFloat(offset % 5) * 20
        window.setFrameOrigin(NSPoint(x:window.frame.minX + shift, y:window.frame.minY - shift))
    }
    // Translate the existing question without creating another window or answering it.
    func refreshLanguage() { render(text()) }

    private func render(_ copy: PromptText) {
        let content = PromptView(title: copy.title, message: copy.message, detail: copy.detail,
                                 negative: copy.negative, positive: copy.positive,
                                 reply: { [weak self] in self?.resolve($0) })
        if let view = window.contentView as? NSHostingView<PromptView> {
            view.rootView = content
        } else {
            window.contentView = NSHostingView(rootView: content)
        }
    }

    func resolve(_ choice: Bool) {
        guard let finish else { return }
        self.finish = nil
        window.parent?.removeChildWindow(window)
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
        guard count > 0 else { throw SteinError(tr(.cannotInspect)) }
        var pids = [pid_t](repeating:0,count:Int(count) + 512)
        let bytes = Int32(pids.count * MemoryLayout<pid_t>.stride)
        let read = proc_listallpids(&pids,bytes)
        guard read > 0, read < pids.count else { throw SteinError(tr(.incompleteSnapshot)) }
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
        guard seenSelf else { throw SteinError(tr(.unknownPaths)) }
    }
    struct Member: Sendable {
        let parent: pid_t
        let started: Date
    }

    static func member(_ pid: pid_t) -> Member? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid,PROC_PIDTBSDINFO,0,&info,size) == size,
              info.pbi_pid == UInt32(pid), info.pbi_uid == getuid() else { return nil }
        let seconds = TimeInterval(info.pbi_start_tvsec) + TimeInterval(info.pbi_start_tvusec) / 1_000_000
        return Member(parent:pid_t(info.pbi_ppid),started:Date(timeIntervalSince1970:seconds))
    }

    struct Members: Sendable {
        var known = [pid_t:Member]()
        var unreadable = Set<pid_t>()
    }

    static func members(_ executables: Set<String>) throws -> [String:Members] {
        guard !executables.isEmpty else { return [:] }
        var grouped = [String:Members]()
        try scan { pid,path in
            guard executables.contains(path) else { return }
            if let info = member(pid) { grouped[path,default:Members()].known[pid] = info }
            else { grouped[path,default:Members()].unreadable.insert(pid) }
        }
        return grouped
    }

    // Some launchers register a child with AppKit while the parent and workers use
    // the same executable. Only accept trees anchored by a registered instance.
    static func family(_ members: [pid_t:Member], owners: Set<AppInstance>) -> [pid_t:Date]? {
        var known = Set<pid_t>()
        for app in owners {
            guard let actual = members[app.pid], actual.started == app.started else { return nil }
            known.insert(app.pid)
        }
        var children = [pid_t:[pid_t]]()
        for (pid,info) in members {
            if let parent = members[info.parent], parent.started <= info.started {
                children[info.parent,default:[]].append(pid)
                children[pid,default:[]].append(info.parent)
            }
        }
        var stack = Array(known)
        while let pid = stack.popLast() {
            for next in children[pid] ?? [] where known.insert(next).inserted { stack.append(next) }
        }
        return known.count == members.count ? members.mapValues(\.started) : nil
    }

    static func label(pid: pid_t, executable: String) -> String {
        let name = (executable as NSString).lastPathComponent
        if let index = executable.range(of:".app/Contents/MacOS/",options:.backwards) {
            let bundle = (String(executable[..<index.lowerBound]) as NSString).lastPathComponent
            if name != bundle { return "\(bundle).app · \(name) (PID \(pid))" }
            return "\(name).app (PID \(pid))"
        }
        return "\(name) (PID \(pid))"
    }

    struct Registration: Sendable {
        let pid: pid_t
        let bundle: URL?
        let identifier: String?
        let executable: URL?
        let name: String?
    }

    static func matches(_ item: Item, bundle: String?, identifier: String?) -> Bool {
        if let path = bundle, item.paths.contains(where: { path == $0 || path.hasPrefix($0 + "/") })
            || item.helperHost(for:path) != nil { return true }
        return identifier.map(item.bundleIDs.contains) ?? false
    }

    static func snapshot(_ items: [Item], registered: [Registration] = []) throws -> [String: Set<String>] {
        var hits = [String: Set<String>]()
        try scan { pid,path in
            var sibling: String?
            if path.localizedCaseInsensitiveContains("helper"),
               let edge = path.range(of:".app/Contents/") {
                sibling = String(path[..<edge.lowerBound]) + ".app"
            }
            for item in items {
                if item.paths.contains(where: { path == $0 || path.hasPrefix($0 + "/") })
                    || sibling.flatMap({ item.helperHost(for:$0) }) != nil {
                    guard !FinderIntegration.canRemain(path,in:item) else { continue }
                    hits[item.id,default:[]].insert(label(pid:pid,executable:path))
                }
            }
        }
        // AppKit can report a process missing from the kernel sample, and vice versa.
        // Either source can block an upgrade. Conflicting bundle information is never exempt.
        for app in registered {
            let bundle = app.bundle?.resolvingSymlinksInPath().path
            for item in items where matches(item,bundle:bundle,identifier:app.identifier) {
                let path = app.executable?.resolvingSymlinksInPath().path
                if let path, let bundle, let id = app.identifier,
                   FinderIntegration.canRemain(path,in:item,bundle:bundle,identifier:id) { continue }
                hits[item.id,default:[]].insert(label(pid:app.pid,executable:path ?? app.name ?? item.name))
            }
        }
        return hits
    }
}

@MainActor private final class LaunchWatch { var changed = false }

@MainActor extension Controller: Interaction {
    func ask(_ text: @escaping () -> PromptText) async -> Bool {
        await withCheckedContinuation { answer in
            enqueue(text) { answer.resume(returning:$0) }
        }
    }
    @discardableResult private func enqueue(_ text: @escaping () -> PromptText, reply: @escaping (Bool) -> Void) -> PromptWindow {
        let prompt = PromptWindow(offset:prompts.count, text:text)
        prompts.append(prompt)
        prompt.finish = { [weak self, weak prompt] value in
            self?.prompts.removeAll { $0 === prompt }
            self?.showPendingWindows()
            reply(value)
        }
        if main == nil && prompts.count == 1 {
            startForeground(with:prompt.window)
        } else {
            showPendingWindows()
        }
        return prompt
    }
    func allow(_ dependency: Update, for roots: [Update]) async -> Bool {
        let dep = dependency.item
        let list = roots.map(\.item.name).joined(separator:", ")
        return await ask {
            let versions = (dep.version.isEmpty ? tr(.notInstalled) : dep.version) + " → " +
                (dependency.target.isEmpty ? tr(.newInstallation) : dependency.target)
            return PromptText(title:tr(.unmonitoredDependency),
                message:"\(dep.name)   \(versions)",
                detail:tr(.dependencyQuestion(list, dep.name)),
                negative:tr(.skipUpdate), positive:tr(.allowUpgrade))
        }
    }
    func choices(for items: [Item], needed: @escaping @MainActor (Set<String>) -> Set<String>) async -> [String: ExitChoice] {
        var answers = [String: ExitChoice]()
        var declined = Set<String>()
        let approved = await approvals(for:items)
        for item in items where approved[item.id] == nil {
            answers[item.id] = .keepSessions
            declined.insert(item.id)
        }
        let cap = 5
        for start in stride(from:0,to:items.count,by:cap) {
            let active = needed(declined)
            let slice = items[start..<min(items.count,start+cap)].filter { active.contains($0.id) && approved[$0.id] != nil }
            guard !slice.isEmpty else { continue }
            let replies: [String: ExitChoice] = await withCheckedContinuation { continuation in
                var pending = [String: ExitChoice]()
                var windows = [String: PromptWindow]()
                for item in slice {
                    guard let original = approved[item.id] else { continue }
                    windows[item.id] = enqueue {
                        PromptText(title:tr(.appInUse),
                            message:tr(.quitQuestion(item.name)),
                            detail: Self.quitMessage(item, approved:original),
                            negative:tr(.remindLater),
                            positive:original.hasTargets ? tr(.quitApp) : tr(.checkAgain))
                    } reply: { answer in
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
        return ProcessTable.matches(item,bundle:app.bundleURL?.resolvingSymlinksInPath().path,
                                    identifier:app.bundleIdentifier)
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

    private func activity(in items: [Item]) async throws -> [String:Set<String>] {
        let registered = NSWorkspace.shared.runningApplications.compactMap { app -> ProcessTable.Registration? in
            guard !app.isTerminated, app.processIdentifier != getpid() else { return nil }
            let binary = app.executableURL
            return .init(pid:app.processIdentifier,bundle:app.bundleURL,identifier:app.bundleIdentifier,
                         executable:binary,name:binary == nil ? app.localizedName : nil)
        }
        return try await Task.detached(priority:.utility) {
            try ProcessTable.snapshot(items,registered:registered)
        }.value
    }

    func running(in installed: [Item]) async throws -> Set<String> {
        Set(try await activity(in:installed).keys)
    }
    private func remaining(_ item: Item) async throws -> Set<String> {
        try await activity(in:[item])[item.id] ?? []
    }

    private func identity(_ app: NSRunningApplication) -> AppInstance {
        let pid = app.processIdentifier
        return AppInstance(pid:pid,started:ProcessTable.member(pid)?.started,
                           path:app.bundleURL?.resolvingSymlinksInPath().path ?? "",
                           identifier:app.bundleIdentifier ?? "",
                           executable:app.executableURL?.resolvingSymlinksInPath().path ?? "")
    }

    private func instances(_ item: Item) -> [AppInstance] {
        NSWorkspace.shared.runningApplications.filter { matches($0,item:item) }.map(identity)
    }

    private func sessions(_ item: Item) -> AppSessions {
        AppSessions.classify(instances(item),item:item)
    }

    func approvals(for items: [Item]) async -> [String:QuitApproval] {
        let records = items.map { ($0,instances($0)) }
        let paths = Set(records.flatMap { $0.1.map(\.executable) })
        guard let families = try? await Task.detached(priority:.utility,operation:{
            try ProcessTable.members(paths)
        }).value else { return [:] }
        var result = [String:QuitApproval]()
        for (item,apps) in records {
            let owners: Set<AppInstance>
            switch AppSessions.classify(apps,item:item) {
            case .none: owners = []
            case .active(let found): owners = found
            case .ambiguous: continue
            }
            let processes = owners.first.flatMap { families[$0.executable] } ?? ProcessTable.Members()
            guard processes.unreadable.isEmpty,
                  let family = ProcessTable.family(processes.known,owners:owners) else { continue }
            let helpers = Set(apps.filter { app in
                guard app.path.hasSuffix(".app"), app.started != nil, app.pid > 0,
                      let host = item.helperHost(for:app.path) else { return false }
                return owners.isEmpty || host == owners.first?.path
            })
            result[item.id] = QuitApproval(owners:owners,helpers:helpers,family:family)
        }
        return result
    }

    static func quitMessage(_ item: Item, approved: QuitApproval) -> String {
        guard approved.hasTargets else {
            return tr(.backgroundOnly)
        }
        let count = approved.owners.count
        let helpers = approved.helpers.count
        let summary = tr(.instanceCounts(count, helpers))
        let note = DesktopStop.handles(item)
            ? tr(.dockerStop) : ""
        let save = tr(.saveBeforeQuit(Policy.quitTimeoutText))
        let reopen = count > 0
            ? tr(.reopenOnce)
            : tr(.stayClosed)
        return summary + "\n" + note + save + "\n" + reopen
    }

    private func target(_ instance: AppInstance) -> NSRunningApplication? {
        guard let app = NSRunningApplication(processIdentifier:instance.pid), !app.isTerminated,
              identity(app) == instance else { return nil }
        return app
    }

    private func checkQuit(_ item: Item, approval: QuitApproval, requested: Set<AppInstance>) async -> QuitCheck {
        var group = ProcessTable.Members()
        if let path = approval.owners.first?.executable {
            guard let members = try? await Task.detached(priority:.utility,operation:{
                try ProcessTable.members([path])
            }).value else { return .unreadable }
            if let current = members[path] { group = current }
        }
        return QuitCheck.evaluate(approval,item:item,requested:requested,apps:instances(item),
                                  live:group.known.mapValues(\.started),unreadable:group.unreadable)
    }

    func quit(_ item: Item, approved: QuitApproval) async -> ExitOutcome {
        await quit(item,approved:approved,timeout:.seconds(Policy.quitTimeout))
    }

    func quit(_ item: Item, approved: QuitApproval, timeout: Duration) async -> ExitOutcome {
        let limit = ContinuousClock.now.advanced(by:timeout)
        // Latch short-lived launches between snapshots. Never send a quit to an unapproved PID.
        let watch = LaunchWatch()
        let center = NSWorkspace.shared.notificationCenter
        let observer = center.addObserver(forName:NSWorkspace.didLaunchApplicationNotification,object:nil,queue:.main) {
            [weak self] event in
            MainActor.assumeIsolated {
                guard let self, let app = event.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                      self.matches(app,item:item) else { return }
                let live = self.identity(app)
                if item.helperHost(for:live.path) == nil && !approved.owners.contains(live) { watch.changed = true }
            }
        }
        defer { center.removeObserver(observer) }
        var requested = Set<AppInstance>()
        func safe() async -> Bool {
            let check = await QuitCheck.confirm(until:limit) {
                guard !watch.changed else { return .changed }
                let result = await self.checkQuit(item,approval:approved,requested:requested)
                return watch.changed ? .changed : result
            }
            guard check == .confirmed, !watch.changed, !Task.isCancelled else {
                let reason = watch.changed ? "launch" : Task.isCancelled ? "cancelled" : check.rawValue
                Logger(subsystem:"app.stein.Stein",category:"Quit").info("Quit paused: \(reason, privacy: .public)")
                return false
            }
            return true
        }
        guard await safe() else { return .keepSessions }
        guard approved.hasTargets else {
            guard let active = try? await remaining(item) else { return .refused }
            return active.isEmpty ? .stopped : .remaining(active,timedOut:false)
        }
        do {
            if let reason = try await installationConflicts(in:[item])[item.id] { return .blocked(reason) }
        } catch { return .refused }
        var original: ClosedApp?
        var desktop: Process?
        if let owner = approved.owners.first, sessions(item) != .none {
            original = await Task.detached(priority:.utility) { ClosedApp.capture(owner) }.value
            guard original != nil else {
                return .blocked(tr(.unknownSignature))
            }
            if DesktopStop.handles(item) {
                let root = URL(fileURLWithPath:owner.path)
                guard let binary = await Task.detached(priority:.utility,operation:{
                    DesktopStop.executable(in:root)
                }).value else {
                    return .blocked(tr(.invalidDockerTool))
                }
                guard await safe() else { return .keepSessions }
                guard ContinuousClock.now < limit else { return .timedOut }
                if approved.owners.contains(where:{ target($0) != nil }) {
                    let service = DesktopStop.process(for:binary)
                    do { try service.run() } catch { return .refused }
                    desktop = service
                    requested = approved.owners
                }
            } else {
                for instance in approved.owners.sorted(by:{ $0.pid < $1.pid }) {
                    guard await safe() else { return .keepSessions }
                    guard ContinuousClock.now < limit else { return .timedOut }
                    guard let app = target(instance) else { continue }
                    if app.terminate() { requested.insert(instance) }
                    else if !app.isTerminated { return .refused }
                    await Task.yield()
                }
            }
        }
        var quietSince: ContinuousClock.Instant?
        var checkedHelpers = false
        var desktopFailed = false
        while ContinuousClock.now < limit {
            guard await safe() else { return .keepSessions }
            if let desktop, !desktop.isRunning { desktopFailed = desktop.terminationStatus != 0 }
            if sessions(item) == .none && desktop?.isRunning != true {
                guard let active = try? await remaining(item) else { return .refused }
                guard await safe() else { return .keepSessions }
                if active.isEmpty {
                    if !requested.isEmpty, let original { return .closed(original) }
                    return .stopped
                }
                // Allow the main app to tear down its own helpers before requesting normal exits.
                if quietSince == nil { quietSince = .now }
                if !checkedHelpers, let since = quietSince, since.duration(to:.now) >= .milliseconds(750) {
                    checkedHelpers = true
                    let candidates = approved.helpers.intersection(instances(item))
                    guard let verified = try? await ClosedApp.verifiedHelpers(candidates,item:item) else { return .refused }
                    for helper in verified.sorted(by:{ $0.pid < $1.pid }) {
                        guard await safe() else { return .keepSessions }
                        guard ContinuousClock.now < limit else { break }
                        guard let app = target(helper) else { continue }
                        // A refusal leaves this helper in the final process report.
                        _ = app.terminate()
                        await Task.yield()
                    }
                }
            }
            if desktopFailed { break }
            do { try await Task.sleep(for:.milliseconds(200)) }
            catch { return .refused }
        }
        guard await safe() else { return .keepSessions }
        guard let active = try? await remaining(item) else { return .refused }
        let gone = !requested.isEmpty && sessions(item) == .none && approved.owners.allSatisfy { target($0) == nil }
        if active.isEmpty && desktop?.isRunning != true {
            if gone, let original { return .closed(original) }
            if requested.isEmpty { return .stopped }
        }
        let outcome = ExitOutcome.remaining(active,timedOut:!desktopFailed,mainExited:gone)
        if gone, let original { return .residual(original,outcome.message) }
        return outcome
    }

    // After a failed quit the original app can still be valid. A leftover helper
    // is not another main instance. Never infer this from a process name alone.
    private func readyToReopen(_ item: Item, upgraded: Bool) async -> Bool {
        guard let active = try? await remaining(item) else { return false }
        if active.isEmpty { return true }
        guard !upgraded, sessions(item) == .none,
              let helpers = try? await ClosedApp.verifiedHelpers(Set(instances(item)),item:item),
              !helpers.isEmpty else { return false }
        let known = Set(helpers.map { ProcessTable.label(pid:$0.pid,executable:$0.executable) })
        guard let latest = try? await remaining(item) else { return false }
        return latest.isSubset(of:known)
    }

    func reopen(_ requests: [ReopenRequest]) async -> [String:String] {
        var warnings = [String:String]()
        let checked: [ClosedApp?]
        do { checked = try await ReopenRequest.validate(requests) }
        catch {
            for request in requests {
                warnings[request.item.id] = tr(.validationStopped)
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
                    ? tr(.newAppUnverified)
                    : tr(.oldAppUnverified)
                continue
            }
            let idle = await readyToReopen(item,upgraded:request.upgraded)
            switch LaunchDecision.decide(candidate,sessions:sessions(item),idle:idle) {
            case .open: break
            case .alreadyRunning: continue
            case .uncertain:
                warnings[key] = tr(.possibleDuplicate)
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
                warnings[key] = tr(.reopenUnconfirmed)
            }
        }
        return warnings
    }
}
