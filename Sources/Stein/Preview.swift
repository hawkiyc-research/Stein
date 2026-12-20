#if DEBUG
import AppKit
import SwiftUI
import SteinCore

@MainActor enum PreviewRunner {
    // Exercise the real views with isolated data. Never register a login agent or run brew.
    // The detached process scan and AppKit window ordering can outlast one frame.
    private static func waitForPrompts(_ count: Int, in model: Controller) async throws {
        let start = ContinuousClock.now
        let deadline = start.advanced(by:.seconds(3))
        while model.prompts.count < count && ContinuousClock.now < deadline {
            try await Task.sleep(for:.milliseconds(5))
        }
        let elapsed = start.duration(to:.now)
        print("Prompt count / time: \(model.prompts.count) / \(elapsed)")
        guard model.prompts.count == count else {
            throw SteinError("Expected \(count) prompts, found \(model.prompts.count) after \(elapsed)")
        }
    }

    static func run(_ model: Controller) {
        let list = [("tendedero","Tendedero","2.2.0","2.3.0"), ("xnviewmp","XnView MP","1.8.0","1.8.1"),
                    ("wget","wget","1.24.5","1.25.0"),("git","git","2.50.0","2.51.0")].map {
            Update(Item(kind: $0.0 == "wget" || $0.0 == "git" ? .formula : .cask,
                        token:$0.0, name:$0.1, version:$0.2),$0.3)
        }
        let privileged = Update(Item(kind:.cask,token:"fuse-t",version:"1.2.7",elevatedRemoval:true),"1.2.9")
        model.installed = list.map(\.item) + [privileged.item]
        model.available = [list[0],privileged] + list.dropFirst()
        model.manualIDs = [privileged.id]
        model.checked = Set(list.prefix(2).map(\.id))
        model.preferences.confirm(model.installed,selection:model.checked)
        let directory = URL(fileURLWithPath:CommandLine.arguments.last!)
        Task {
            do {
                try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
                guard model.selectable == Set(list.map(\.id)) else { throw SteinError("Manual update was selectable") }
                model.manualIDs = []
                model.authorizationIDs = [privileged.id]
                guard model.selectable.contains(privileged.id) else { throw SteinError("Authorization disabled selection") }
                // Check NSWindow delegate paths without registering, persisting or upgrading.
                let executable = Bundle.main.executableURL!.resolvingSymlinksInPath().path
                let probe = Item(token:"self",version:"0",paths:[executable])
                guard try await model.running(in:[probe]) == [probe.id] else { throw SteinError("Process lookup") }
                model.present(.selection)
                guard let selection = NSApp.windows.first(where:{ $0.delegate === model }) else { throw SteinError("No selection") }
                selection.performClose(nil)
                guard model.screen == .reminder,
                      let reminder = NSApp.windows.first(where:{ $0.delegate === model }) else { throw SteinError("Missing reminder") }
                model.reminder = .hour
                let now = Date()
                reminder.performClose(nil)
                guard model.screen == .idle, NSApp.activationPolicy() == .accessory,
                      let due = model.preferences.nextDeadline, abs(due.timeIntervalSince(now)-Policy.day) < 5
                else { throw SteinError("Default close reminder or activation policy") }
                let ask = Task { await model.ask { PromptText(title:"Stein",message:"Test",detail:"",negative:"No",positive:"Yes") } }
                try await waitForPrompts(1,in:model)
                guard let last = model.prompts.last else { throw SteinError("Missing prompt") }
                last.window.performClose(nil)
                guard await ask.value == false, model.prompts.isEmpty else { throw SteinError("Prompt cancel") }
                let quit = Task { await model.choices(for:Array(model.installed.prefix(2))) { declined in
                    declined.isEmpty ? Set(model.installed.prefix(2).map(\.id)) : []
                } }
                try await waitForPrompts(2,in:model)
                model.prompts.last?.window.performClose(nil)
                guard await quit.value.count == 2, model.prompts.isEmpty else { throw SteinError("Withdraw prompts") }
                model.hide()
                print("Process lookup, window close, 24h reminder, prompt withdrawal and Dock checks passed.")
                let demo = [tr("繪圖工具 A","Drawing App A"), tr("轉檔工具 B","Converter B"),
                            tr("共用套件 F","Shared library F")].enumerated().map { index, name in
                    Update(Item(token:"example-\(index)",name:name,version:"1.0"),"1.1")
                }
                let group = QuitApproval(owners:Set([Int32(1),2].map {
                    AppInstance(pid:$0,started:now,path:"/Applications/abc.app",identifier:"abc",executable:"abc")
                }))
                let prompt = PromptWindow(offset:0) {
                    PromptText(title:tr("程式正在執行","App in use"),message:tr("要關閉 abc 嗎？","Quit abc?"),
                        detail:Controller.quitMessage(list[0].item,approved:group),negative:tr("稍後提醒","Remind Me Later"),
                        positive:tr("關閉 App","Quit App"))
                }
                if let content = prompt.window.contentView {
                    prompt.window.orderFrontRegardless()
                    try await Task.sleep(for:.milliseconds(200))
                    if let rep = content.bitmapImageRepForCachingDisplay(in:content.bounds) {
                        content.cacheDisplay(in:content.bounds,to:rep)
                        try rep.representation(using:.png,properties:[:])?.write(to:directory.appendingPathComponent("quit.png"))
                    }
                    prompt.window.orderOut(nil)
                }
                model.batch = .example([
                    (demo[0],.failed(ExitOutcome.remaining(["abc_helper_1.app (PID 2433)"],timedOut:true,mainExited:true).message)),
                    (privileged,.manual), (demo[1],.verified), (demo[2],.verified), (list[2],.verified)
                ], parents:[demo[2].id:[demo[1].item.name]])
                let pages: [(Screen, String, PermissionStatus)] = [
                    (.home,"home-setup",.init(management:.denied,login:.approval)),
                    (.home,"home-partial",.init(management:.allowed,login:.approval)),
                    (.home,"home-error",.init(management:.unavailable,login:.unavailable("SM 17"))),
                    (.selection,"selection-locked",.init(management:.denied,login:.approval))
                ] + [Screen.home,.picker,.paused,.selection,.reminder,.current,.progress].map {
                    ($0,String(describing:$0),PermissionStatus(management:.allowed))
                }
                for (screen,name,status) in pages {
                    model.screen = screen
                    model.permissions.preview(status)
                    let view = NSHostingView(rootView: SteinView(model:model))
                    let window = SteinWindow.make(size: screen.size)
                    window.contentView = view
                    window.orderFrontRegardless()
                    try await Task.sleep(for:.milliseconds(240))
                    window.displayIfNeeded()
                    if screen == .home || screen == .paused {
                        guard view.bounds.height <= screen.size.height + 1 else {
                            throw SteinError("Unexpected height for \(name): \(view.bounds.height)")
                        }
                    }
                    guard let rep = view.bitmapImageRepForCachingDisplay(in:view.bounds) else { throw SteinError("Preview capture unavailable") }
                    view.cacheDisplay(in:view.bounds,to:rep)
                    guard let data = rep.representation(using:.png,properties:[:]) else { throw SteinError("PNG encoding") }
                    try data.write(to:directory.appendingPathComponent("\(name).png"))
                    window.orderOut(nil)
                    window.contentView = nil
                }
                exit(0)
            } catch { NSLog("Preview failed: %@", error.localizedDescription); exit(1) }
        }
    }
}
#endif
