import AppKit

// A login agent opens the UI app through Launch Services so manual reopen events
// reach the same instance. It exits as soon as Launch Services answers.
let app = Bundle.main.executableURL!.deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()
let configuration = NSWorkspace.OpenConfiguration()
configuration.activates = false
configuration.arguments = ["--background"]
if NSRunningApplication.runningApplications(withBundleIdentifier: "app.stein.Stein").isEmpty {
    NSWorkspace.shared.openApplication(at: app, configuration: configuration) { _, error in
        if let error { NSLog("Stein login: %@", error.localizedDescription) }
        exit(error == nil ? EXIT_SUCCESS : EXIT_FAILURE)
    }
    dispatchMain()
}
