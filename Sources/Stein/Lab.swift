#if STEIN_LAB
import AppKit
import SteinCore
import SteinBridge

// Compiled exclusively into a separate, non-distributable test identity.
enum Lab {
    static let root: URL = {
        guard let inventory = try? Inventory.locate() else { exit(78) }
        return inventory.prefix.deletingLastPathComponent()
    }()
    static func note(_ message: String) {
        let path = root.appendingPathComponent("stein-\(getpid()).log")
        let line = "\(Date().timeIntervalSince1970) " + message + "\n"
        if !FileManager.default.fileExists(atPath:path.path) { FileManager.default.createFile(atPath:path.path,contents:nil) }
        if let f = try? FileHandle(forWritingTo:path) {
            defer { try? f.close() }
            _ = try? f.seekToEnd()
            try? f.write(contentsOf:Data(line.utf8))
        }
    }
    static func record(_ batch: BatchResult) {
        note("result PID \(getpid()) version \(Bundle.main.infoDictionary!["CFBundleShortVersionString"]!)")
        for id in batch.order { note("\(id) \(String(describing:batch.states[id]))") }
    }
}

@MainActor extension Controller {
    func startLab() async {
        do {
            let items = try await Inventory.locate().read()
            guard items.count == 2, Set(items.compactMap(\.component)).count == 2,
                  items.allSatisfy({ $0.prefix.hasPrefix(Lab.root.path + "/") }) else { throw Pair.invalid }
            installed = items
            checked = Set(monitorRows.map(\.id))
            screen = .picker
            confirmPicker()
            Lab.note("start PID \(getpid()) version \(Bundle.main.infoDictionary!["CFBundleShortVersionString"]!)")
            var last = ""
            var started = false
            while true {
                try await Task.sleep(for:.milliseconds(200))
                let current = "\(screen) main=\(permissions.status.management) updater=\(String(describing:permissions.status.updater)) ready=\(permissions.canProceed)"
                if current != last { Lab.note(current + " " + warning); last = current }
                if screen == .home && permissions.canProceed && !started &&
                    FileManager.default.fileExists(atPath:Lab.root.appendingPathComponent("run").path) {
                    started = true
                    checkManually()
                }
                if screen == .selection && started && permissions.canProceed && !permissions.validating {
                    guard (1...2).contains(available.count), updateRows.count == 1, checked.count == 1,
                          available.allSatisfy({ $0.item.component != nil }) else { throw Pair.invalid }
                    Lab.note("one selection for " + available.map { $0.item.token + " " + $0.target }.joined(separator:", "))
                    startUpgrade()
                    return
                }
            }
        } catch { Lab.note(error.localizedDescription) }
    }
}
#endif
