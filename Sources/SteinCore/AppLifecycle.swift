import Foundation
import Security

/// Identifies a single running top-level app without reading windows, profiles or arguments.
public struct AppInstance: Sendable, Equatable {
    public let pid: Int32
    public let started: Date?
    public let path, identifier, executable: String

    public init(pid: Int32, started: Date?, path: String, identifier: String, executable: String) {
        self.pid = pid; self.started = started; self.path = path
        self.identifier = identifier; self.executable = executable
    }
}

public enum AppSessions: Equatable, Sendable {
    case none, single(AppInstance), ambiguous

    public static func classify(_ matches: [AppInstance], item: Item) -> AppSessions {
        var owner: AppInstance?
        for app in matches {
            // Count top-level owners only. Embedded helper apps are checked at exit.
            guard !app.path.isEmpty, app.path.hasSuffix(".app") else { return .ambiguous }
            let nested = item.paths.contains { app.path.hasPrefix($0 + "/") }
            if !item.paths.contains(app.path) && nested && (item.kind == .cask || app.path.contains(".app/")) { continue }
            guard item.paths.contains(app.path) || (item.kind == .formula && nested),
                  app.pid > 0, !app.identifier.isEmpty, !app.executable.isEmpty else { return .ambiguous }
            if let owner, owner != app { return .ambiguous }
            owner = app
        }
        return owner.map { .single($0) } ?? .none
    }

    public static var caution: String {
        tr("有多個執行實例，或無法確認是哪一份 App。請先自行保存工作並退出，再檢查更新。",
           "Multiple instances or an uncertain app identity. Save your sessions and quit manually before checking again.")
    }
}

/// Kept only for the current batch. Never replay command lines or open documents.
public struct ClosedApp: Equatable, Sendable {
    public let path, identifier, executable: String
    let build, version: String
    let team: String?
    let hash: Data
    let signingID: String

    private static func read(at path: String, verify: Bool) -> ClosedApp? {
        // Bundle caches Info.plist across an in-place upgrade. Read the on-disk metadata instead.
        let root = URL(fileURLWithPath:path, isDirectory:true)
        let plist = root.appendingPathComponent("Contents/Info.plist")
        guard root.pathExtension == "app", root.resolvingSymlinksInPath().path == path,
              plist.resolvingSymlinksInPath().path == plist.path,
              let data = try? Data(contentsOf:plist),
              let fields = try? PropertyListSerialization.propertyList(from:data, format:nil) as? [String:Any],
              let id = fields["CFBundleIdentifier"] as? String, !id.isEmpty,
              let name = fields["CFBundleExecutable"] as? String,
              !name.isEmpty, name != ".", name != "..", !name.contains("/") else { return nil }
        let binary = root.appendingPathComponent("Contents/MacOS").appendingPathComponent(name)
        guard binary.resolvingSymlinksInPath().path == binary.path,
              FileManager.default.isExecutableFile(atPath:binary.path) else { return nil }

        var raw: SecStaticCode?
        var info: CFDictionary?
        guard SecStaticCodeCreateWithPath(root as CFURL, [], &raw) == errSecSuccess, let code = raw,
              SecCodeCopySigningInformation(code, SecCSFlags(rawValue:kSecCSSigningInformation), &info) == errSecSuccess,
              let values = info as? [String:Any],
              let signingID = values[kSecCodeInfoIdentifier as String] as? String,
              let hash = values[kSecCodeInfoUnique as String] as? Data, !hash.isEmpty else { return nil }
        let team = values[kSecCodeInfoTeamIdentifier as String] as? String
        if verify {
            var requirement: SecRequirement?
            if team != nil {
                guard SecRequirementCreateWithString("anchor apple generic" as CFString, [], &requirement) == errSecSuccess,
                      requirement != nil else { return nil }
            }
            let flags = SecCSFlags(rawValue:kSecCSCheckNestedCode | kSecCSCheckAllArchitectures | kSecCSStrictValidate)
            guard SecStaticCodeCheckValidity(code, flags, requirement) == errSecSuccess else { return nil }
        }
        return ClosedApp(path:path,identifier:id,executable:binary.path,
                         build:fields["CFBundleVersion"] as? String ?? "",
                         version:fields["CFBundleShortVersionString"] as? String ?? "",
                         team:team,hash:hash,signingID:signingID)
    }

    public static func capture(_ app: AppInstance) -> ClosedApp? {
        guard let original = read(at:app.path, verify:false),
              original.identifier == app.identifier, original.executable == app.executable else { return nil }
        return original
    }

    func accepts(_ candidate: ClosedApp, upgraded: Bool) -> Bool {
        if candidate == self { return true }
        // On a failed or deferred upgrade only the signed original is eligible.
        return upgraded && candidate.path == path && candidate.identifier == identifier
            && candidate.signingID == signingID && team?.isEmpty == false && candidate.team == team
    }

    public func validated(upgraded: Bool) -> ClosedApp? {
        guard let candidate = Self.read(at:path, verify:true), accepts(candidate,upgraded:upgraded) else { return nil }
        return candidate
    }

    public func stillInstalled() -> Bool { Self.read(at:path,verify:false) == self }
}

public enum LaunchDecision: Equatable {
    case open, alreadyRunning, uncertain

    public static func decide(_ app: ClosedApp, sessions: AppSessions, idle: Bool) -> LaunchDecision {
        switch sessions {
        case .single(let owner) where owner.path == app.path && owner.identifier == app.identifier
            && owner.executable == app.executable: return .alreadyRunning
        case .none where idle: return .open
        default: return .uncertain
        }
    }
}

public struct ReopenRequest: Sendable {
    public let item: Item
    public let original: ClosedApp
    public let upgraded: Bool

    public static func validate(_ requests: [ReopenRequest]) async throws -> [ClosedApp?] {
        // Use the lower concurrency budget for expensive recursive signature checks.
        try await boundedMap(requests,brew:true) { $0.original.validated(upgraded:$0.upgraded) }
    }
}
