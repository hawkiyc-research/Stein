import AppKit

// This isolated app has two windows but only one process. It never opens user documents.
final class Delegate: NSObject, NSApplicationDelegate {
    var asked = false
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard !asked else { return .terminateNow }
        asked = true
        if CommandLine.arguments.contains("--refuse-once") { return .terminateCancel }
        if let index = CommandLine.arguments.firstIndex(of:"--delay-quit"), CommandLine.arguments.count > index + 1 {
            FileManager.default.createFile(atPath:CommandLine.arguments[index+1],contents:Data())
            DispatchQueue.main.asyncAfter(deadline:.now()+2) { NSApp.reply(toApplicationShouldTerminate:true) }
            return .terminateLater
        }
        return .terminateNow
    }
}

let delegate = Delegate()
let app = NSApplication.shared
app.delegate = delegate
app.setActivationPolicy(.accessory)
let windows = (0..<2).map { _ in
    NSWindow(contentRect:NSRect(x:0,y:0,width:160,height:90),styleMask:.titled,backing:.buffered,defer:false)
}
// Keep the emergency cleanup outside the 90-second production quit window.
Timer.scheduledTimer(withTimeInterval:120,repeats:false) { _ in NSApp.terminate(nil) }
withExtendedLifetime(windows) { app.run() }
