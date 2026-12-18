import AppKit

// This isolated app has two windows but only one process. It never opens user documents.
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let windows = (0..<2).map { _ in
    NSWindow(contentRect:NSRect(x:0,y:0,width:160,height:90),styleMask:.titled,backing:.buffered,defer:false)
}
// Leave no running fixture behind if the test host stops unexpectedly.
Timer.scheduledTimer(withTimeInterval:90,repeats:false) { _ in NSApp.terminate(nil) }
withExtendedLifetime(windows) { app.run() }
