import SteinLocalization
import CryptoKit
import Foundation
import Security

/// A single registered process, without documents, arguments or window titles.
public struct AppInstance: Sendable, Hashable {
    public let pid: Int32
    public let started: Date?
    public let path, identifier, executable: String

    public init(pid: Int32, started: Date?, path: String, identifier: String, executable: String) {
        self.pid = pid; self.started = started; self.path = path
        self.identifier = identifier; self.executable = executable
    }
}

public extension Item {
    // A sibling name is a discovery hint only. It never authorizes a quit.
    func helperHost(for path: String) -> String? {
        for root in paths where root.hasSuffix(".app") {
            if path.hasPrefix(root + "/Contents/") { return root }
            let stem = String(root.dropLast(4))
            guard path.hasPrefix(stem), path.hasSuffix(".app") else { continue }
            let tail = path.dropFirst(stem.count).dropLast(4)
            guard !tail.contains("/") else { continue }
            if tail.range(of:#"(?i)^[ _.-]+helper(?:[ _.-]+[a-z0-9() _.-]+)?$"#,
                          options:.regularExpression) != nil { return root }
        }
        if kind == .formula, let edge = path.range(of:".app/Contents/"),
           paths.contains(where:{ path.hasPrefix($0 + "/") }) {
            return String(path[..<edge.lowerBound]) + ".app"
        }
        return nil
    }
}

public enum AppSessions: Equatable, Sendable {
    case none, active(Set<AppInstance>), ambiguous

    public static func classify(_ matches: [AppInstance], item: Item) -> AppSessions {
        var owners = Set<AppInstance>()
        for app in matches {
            if item.helperHost(for:app.path) != nil { continue }
            guard app.path.hasSuffix(".app"), app.pid > 0, app.started != nil,
                  !app.identifier.isEmpty, !app.executable.isEmpty,
                  item.paths.contains(app.path) || (item.kind == .formula &&
                    item.paths.contains(where:{ app.path.hasPrefix($0 + "/") })) else { return .ambiguous }
            if let first = owners.first {
                guard app.path == first.path, app.identifier == first.identifier,
                      app.executable == first.executable else { return .ambiguous }
            }
            owners.insert(app)
        }
        guard Set(owners.map(\.pid)).count == owners.count else { return .ambiguous }
        return owners.isEmpty ? .none : .active(owners)
    }

    public static var caution: String {
        tr(.instanceChanged)
    }
}

/// Freeze both the apps shown in the dialog and the original executable's process family.
public struct QuitApproval: Equatable, Sendable {
    public let owners, helpers: Set<AppInstance>
    public let family: [Int32:Date]
    public var hasTargets: Bool { !owners.isEmpty || !helpers.isEmpty }

    public init(owners: Set<AppInstance>, helpers: Set<AppInstance> = [], family: [Int32:Date] = [:]) {
        self.owners = owners
        self.helpers = helpers
        self.family = family
    }

    public func permits(_ sessions: AppSessions, processes: [Int32:Date]) -> Bool {
        guard processes.allSatisfy({ family[$0.key] == $0.value }) else { return false }
        switch sessions {
        case .none: return true
        case .active(let current): return current.isSubset(of:owners)
        case .ambiguous: return false
        }
    }
}

/// Kept only for the current batch. Never replay command lines or open documents.
public struct ClosedApp: Codable, Equatable, Sendable {
    public let path, identifier, executable: String
    package let build, version: String
    package let team: String?
    package let hash: Data
    package let signingID: String
    package let signerSHA256: Data?

    package static func read(at path: String, verify: Bool) -> ClosedApp? {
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
        // A CodeDirectory hash identifies one build. Only the leaf certificate
        // identifies a signer across builds without an Apple Team ID.
        let signerSHA256: Data?
        if team == nil, let chain = values[kSecCodeInfoCertificates as String] as? [SecCertificate],
           let leaf = chain.first {
            signerSHA256 = Data(SHA256.hash(data:SecCertificateCopyData(leaf) as Data))
        } else {
            signerSHA256 = nil
        }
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
                         team:team,hash:hash,signingID:signingID,signerSHA256:signerSHA256)
    }

    public static func capture(_ app: AppInstance) -> ClosedApp? {
        guard let original = read(at:app.path, verify:false),
              original.identifier == app.identifier, original.executable == app.executable else { return nil }
        // Trust a new certificate baseline only for the verified, running build.
        if original.signerSHA256 != nil {
            guard read(at:app.path,verify:true) == original, original.isRunningCode(app.pid) else { return nil }
        }
        return original
    }

    // Compare the running code with the signed file. An app name, a common identifier
    // prefix, or a matching executable name alone is never proof of ownership.
    package func isRunningCode(_ pid: Int32) -> Bool {
        var code: SecCode?
        var disk: SecStaticCode?
        var info: CFDictionary?
        let attrs = [kSecGuestAttributePid as String: NSNumber(value:pid)] as CFDictionary
        guard SecCodeCopyGuestWithAttributes(nil,attrs,[],&code) == errSecSuccess, let code,
              SecCodeCheckValidity(code,[],nil) == errSecSuccess,
              SecCodeCopyStaticCode(code,[],&disk) == errSecSuccess, let disk,
              SecCodeCopySigningInformation(disk,SecCSFlags(rawValue:kSecCSSigningInformation),&info) == errSecSuccess,
              let values = info as? [String:Any] else { return false }
        return values[kSecCodeInfoUnique as String] as? Data == hash
    }

    public static func verifiedHelpers(_ candidates: Set<AppInstance>, item: Item) async throws -> Set<AppInstance> {
        let grouped = Dictionary(grouping:candidates) { item.helperHost(for:$0.path) ?? "" }
        let hosts = try await boundedMap(Array(grouped.keys),brew:true) { read(at:$0,verify:true) }
        let byPath = Dictionary(uniqueKeysWithValues:hosts.compactMap { $0 }.map { ($0.path,$0) })
        let files = Dictionary(grouping:candidates,by:\.path)
        let verified = try await boundedMap(Array(files.keys),brew:true) { path -> [AppInstance] in
            guard let root = item.helperHost(for:path), let host = byPath[root],
                  let child = read(at:path,verify:true), child.team == host.team else { return [] }
            // A verified outer bundle seals its nested code. Outside it, require a common
            // publisher or explicit receipt ownership for two locally signed bundles.
            if !path.hasPrefix(root + "/Contents/"), host.team?.isEmpty != false {
                guard item.paths.contains(path), item.bundleIDs.contains(child.identifier),
                      child.identifier.hasPrefix(host.identifier + ".") else { return [] }
            }
            return (files[path] ?? []).filter {
                $0.started != nil && $0.executable == child.executable &&
                    $0.identifier == child.identifier && child.isRunningCode($0.pid)
            }
        }
        return Set(verified.joined())
    }

    func accepts(_ candidate: ClosedApp, upgraded: Bool) -> Bool {
        if candidate == self { return true }
        // On a failed or deferred upgrade only the signed original is eligible.
        guard upgraded, candidate.path == path, candidate.identifier == identifier,
              candidate.signingID == signingID, candidate.team == team else { return false }
        if let team { return !team.isEmpty }
        guard let signerSHA256, signerSHA256.count == SHA256.Digest.byteCount else { return false }
        return candidate.signerSHA256 == signerSHA256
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
        case .active(let owners) where !owners.isEmpty && owners.allSatisfy({
            $0.path == app.path && $0.identifier == app.identifier && $0.executable == app.executable
        }): return .alreadyRunning
        case .none where idle: return .open
        default: return .uncertain
        }
    }
}

public struct ReopenRequest: Codable, Sendable {
    public let item: Item
    public let original: ClosedApp
    public let upgraded: Bool

    public static func validate(_ requests: [ReopenRequest]) async throws -> [ClosedApp?] {
        // Use the lower concurrency budget for expensive recursive signature checks.
        try await boundedMap(requests,brew:true) { $0.original.validated(upgraded:$0.upgraded) }
    }
}
