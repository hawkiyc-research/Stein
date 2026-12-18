import AppKit
import SteinCore

MainActor.assumeIsolated {
    let application = NSApplication.shared
    let controller = Controller()
    application.delegate = controller
    application.setActivationPolicy(.accessory)
    withExtendedLifetime(controller) { application.run() }
}
