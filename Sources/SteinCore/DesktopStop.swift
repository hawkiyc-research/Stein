import Foundation
import Security

/// Keep Docker's backend and nested UI under Desktop's own shutdown lifecycle.
public enum DesktopStop {
    public static func handles(_ item: Item) -> Bool {
        item.kind == .cask && (item.bundleIDs.contains("com.docker.docker")
            || item.bundleIDs.contains("com.electron.dockerdesktop")
            || (item.tap == "homebrew/cask" && item.token == "docker-desktop"))
    }

    public static let arguments = ["desktop","stop","--timeout",String(Int(Policy.quitTimeout))]

    // Use only the signed plugin inside the Homebrew-managed application.
    // Never search PATH, read user plugin overrides, or use a forced stop.
    public static func executable(in root: URL) -> URL? {
        let app = root.resolvingSymlinksInPath()
        guard app.pathExtension == "app", Bundle(url:app)?.bundleIdentifier == "com.docker.docker" else { return nil }
        let binary = app.appendingPathComponent("Contents/Resources/cli-plugins/docker-desktop")
        guard binary.resolvingSymlinksInPath().path == binary.path,
              FileManager.default.isExecutableFile(atPath:binary.path) else { return nil }
        var code: SecStaticCode?
        var requirement: SecRequirement?
        let rule = #"anchor apple generic and identifier "docker-desktop" and certificate leaf[subject.OU] = "9BNSXJN65R""#
        guard SecStaticCodeCreateWithPath(binary as CFURL, [], &code) == errSecSuccess, let code,
              SecRequirementCreateWithString(rule as CFString, [], &requirement) == errSecSuccess,
              let requirement, SecStaticCodeCheckValidity(code, [], requirement) == errSecSuccess else { return nil }
        return binary
    }

    public static func process(for executable: URL) -> Process {
        let task = Process()
        task.executableURL = executable
        task.arguments = arguments
        task.standardInput = FileHandle.nullDevice
        task.standardOutput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice
        task.currentDirectoryURL = URL(fileURLWithPath:"/")
        return task
    }
}
