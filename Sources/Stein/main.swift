import AppKit
import SteinCore
import SteinPermissions

// The probe must exit before AppKit, preferences, login registration or Homebrew.
if CommandLine.arguments.dropFirst().first == STEIN_PERMISSION_PROBE {
    _exit(stein_permission_child())
}

MainActor.assumeIsolated {
    let application = NSApplication.shared
    let controller = Controller()
    application.delegate = controller
    application.setActivationPolicy(.accessory)
    withExtendedLifetime(controller) { application.run() }
}
