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
    static func busy(_ items: [Item]) throws -> Set<String> {
        let count = proc_listallpids(nil, 0)
        guard count > 0 else { throw SteinError(tr("無法讀取執行狀態","Cannot inspect running processes")) }
        var pids = [pid_t](repeating:0,count:Int(count) + 512)
        let bytes = Int32(pids.count * MemoryLayout<pid_t>.stride)
        let read = proc_listallpids(&pids,bytes)
        guard read > 0, read < pids.count else { throw SteinError(tr("無法確認執行狀態","Incomplete process snapshot")) }
        var hits = Set<String>()
        var buffer = [CChar](repeating:0,count:4096)
        var seenSelf = false
        for pid in pids.prefix(Int(read)) where pid > 0 {
            guard proc_pidpath(pid,&buffer,4096) > 0 else { continue }
            if pid == getpid() { seenSelf = true }
            let path = String(cString:buffer)
            if path.hasPrefix("/System/") || path.hasPrefix("/usr/lib/") { continue }
            for item in items where !hits.contains(item.id) {
                if item.paths.contains(where: { path == $0 || path.hasPrefix($0 + "/") }) { hits.insert(item.id) }
            }
        }
        guard seenSelf else { throw SteinError(tr("無法查核程式路徑","Cannot verify executable paths")) }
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
        let cap = 5
        for start in stride(from:0,to:items.count,by:cap) {
            let active = needed(declined)
            let slice = items[start..<min(items.count,start+cap)].filter { active.contains($0.id) }
            guard !slice.isEmpty else { continue }
            let replies: [String: ExitChoice] = await withCheckedContinuation { continuation in
                var pending = [String: ExitChoice]()
                var windows = [String: PromptWindow]()
                for item in slice {
                    windows[item.id] = enqueue(title:tr("程式正在執行","App in use"),
                        message:tr("要關閉 \(item.name) 嗎？","Quit \(item.name)?"),
                        detail:tr("請先儲存工作。Stein 最多等待 60 秒，絕不強制關閉。","Save your work first. Stein waits up to 60 seconds and never forces a quit."),
                        negative:tr("稍後提醒","Remind Me Later"),positive:tr("關閉 App","Quit App")) { answer in
                        windows[item.id] = nil
                        pending[item.id] = answer ? .quit : .later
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
    func running(in installed: [Item]) async throws -> Set<String> {
        let busy = try await Task.detached(priority:.utility) { try ProcessTable.busy(installed) }.value
        let apps = NSWorkspace.shared.runningApplications
        return busy.union(installed.compactMap { item in
            apps.contains(where:{ matches($0,item:item) }) ? item.id : nil
        })
    }
    func quit(_ item: Item) async -> ExitOutcome {
        let apps = NSWorkspace.shared.runningApplications.filter { matches($0,item:item) }
        let parents = apps.filter { app in
            guard let path = app.bundleURL?.resolvingSymlinksInPath().path else { return false }
            return item.paths.contains(path) || (item.kind == .formula && item.paths.contains { path.hasPrefix($0 + "/") })
        }
        if parents.isEmpty {
            do { return try await running(in:[item]).isEmpty ? .stopped : .refused }
            catch { return .refused }
        }
        let limit = ContinuousClock.now.advanced(by:.seconds(Policy.quitTimeout))
        for app in parents where !app.isTerminated {
            if !app.terminate() && !app.isTerminated { return .refused }
        }
        while ContinuousClock.now < limit {
            if parents.allSatisfy(\.isTerminated) {
                do { if try await running(in:[item]).isEmpty { return .stopped } }
                catch { return .refused }
            }
            do { try await Task.sleep(for:.milliseconds(250)) }
            catch { return .refused }
        }
        return .timedOut
    }
}
