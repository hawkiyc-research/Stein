import Foundation
import SteinAuthorization

struct Output: Sendable {
    let code: Int32
    let data: Data
    let errors: String
    var text: String { String(decoding: data, as: UTF8.self) }
    var failure: SteinError {
        let raw = [text, errors].filter { !$0.isEmpty }.joined(separator: "\n")
        let detail = raw.replacingOccurrences(of: #"https?://\S+"#, with: "[URL]", options: .regularExpression)
            .replacingOccurrences(of: NSHomeDirectory(), with: "~").trimmingCharacters(in: .whitespacesAndNewlines)
        return SteinError("Homebrew (\(code)) · " + String(detail.suffix(700)))
    }
}

protocol Executing: Sendable {
    func run(_ args: [String]) async throws -> Output
    var canAuthorize: Bool { get }
}

extension Executing {
    var canAuthorize: Bool { false }
}

struct AuthorizationCancelled: Error {}

// Only an explicitly selected upgrade gets a single-use connection to the helper.
// The password pipe belongs to sudo. Stein only observes success or cancellation.
struct UpgradeAuthorization {
    let signal: AuthorizationSignal

    static func configure(_ env: inout [String:String], args: [String], validatedTool: String?) throws -> Self? {
        for key in AskPass.keys { env[key] = nil }
        guard args.first == "upgrade", !args.contains("--dry-run"),
              let name = args.last, args.count > 2, AskPass.validName(name),
              env["HOMEBREW_NO_SUDO"] == nil, let validatedTool else {
            env["HOMEBREW_NO_SUDO"] = "1"
            return nil
        }
        guard let signal = AuthorizationSignal.create() else { throw AdministratorRequired() }
        env["SUDO_ASKPASS"] = validatedTool
        env[AskPass.session] = signal.id.uuidString
        env[AskPass.parent] = String(getpid())
        env[AskPass.package] = name
        env[AskPass.language] = Language.isChinese ? "zh-Hant" : "en"
        return Self(signal:signal)
    }

    func finish() throws {
        switch signal.state {
        case .active: break
        case .cancelled: throw AuthorizationCancelled()
        case .unavailable: throw AdministratorRequired()
        }
    }
}

public enum AuthorizationEvent: Sendable {
    case started(PromptChannel, item: String, kind: Kind, brewPID: Int32)
    case finished(UUID)
}
public typealias AuthorizationListener = @MainActor @Sendable (AuthorizationEvent) -> Void

struct BrewProcess: Executing {
    let binary: URL
    let authorizationListener: AuthorizationListener?

    init(binary: URL, authorizationListener: AuthorizationListener? = nil) {
        self.binary = binary
        self.authorizationListener = authorizationListener
    }
    private static let installedTool = AskPass.bundledTool().flatMap { AskPass.validateTool($0) ? $0 : nil }
    var canAuthorize: Bool { Self.installedTool != nil }
    private final class Capture: @unchecked Sendable {
        var data = Data()
        var exceeded = false
        var error: Error?
        func drain(_ handle: FileHandle, cap: Int, tail: Bool) {
            defer { try? handle.close() }
            do {
                while let block = try handle.read(upToCount: 65536), !block.isEmpty {
                    if tail {
                        data.append(block)
                        if data.count > cap { data = Data(data.suffix(cap)) }
                    } else if data.count + block.count > cap { exceeded = true }
                    else { data.append(block) }
                }
            } catch { self.error = error }
        }
    }
    func run(_ args: [String]) async throws -> Output {
        try Task.checkCancellation()
        // A started upgrade runs to completion. Homebrew owns its network retries and deadlines.
        let result: Output = try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                let process = Process()
                process.executableURL = binary
                process.arguments = args
                process.currentDirectoryURL = binary.deletingLastPathComponent().deletingLastPathComponent()
                var env = ProcessInfo.processInfo.environment
                env["PATH"] = binary.deletingLastPathComponent().path + ":/usr/bin:/bin:/usr/sbin:/sbin:/usr/local/bin"
                for key in ["NO_AUTO_UPDATE", "NO_ANALYTICS", "NO_INSTALLED_DEPENDENTS_CHECK",
                            "NO_INSTALL_CLEANUP", "NO_COLOR", "NO_ENV_HINTS", "NO_ASK", "NO_UPGRADE_QUIT_CASKS"] {
                    env["HOMEBREW_" + key] = "1"
                }
                #if STEIN_LAB
                let root = binary.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
                env["HOMEBREW_CACHE"] = root.appendingPathComponent("cache").path
                env["XDG_CONFIG_HOME"] = root.appendingPathComponent("config").path
                env["HOMEBREW_TEMP"] = root.appendingPathComponent("staging").path
                env["HOMEBREW_LOGS"] = root.appendingPathComponent("logs").path
                env["HOMEBREW_CASK_OPTS"] = "--appdir=" + root.appendingPathComponent("apps").path
                env["HOMEBREW_NO_INSTALL_FROM_API"] = "1"
                env["HOMEBREW_NO_SUDO"] = "1"
                #endif
                env["LC_ALL"] = "en_US.UTF-8"
                env["GIT_TERMINAL_PROMPT"] = "0"
                env["HOMEBREW_NO_EMOJI"] = "1"
                env["NONINTERACTIVE"] = "1"
                let authorization: UpgradeAuthorization?
                do {
                    var tool: String?
                    if args.first == "upgrade", !args.contains("--dry-run"), let path = Self.installedTool {
                        guard AskPass.validateTool(path) else { throw AdministratorRequired() }
                        tool = path
                    }
                    authorization = try UpgradeAuthorization.configure(&env,args:args,validatedTool:tool)
                } catch {
                    continuation.resume(throwing:error)
                    return
                }
                process.environment = env
                process.standardInput = FileHandle.nullDevice
                let stdout = Pipe(), stderr = Pipe()
                process.standardOutput = stdout
                process.standardError = stderr
                do {
                    // Register before launch so an immediately arriving request is retained.
                    let prompt: PromptChannel?
                    if let authorization {
                        guard authorizationListener != nil,
                              let channel = PromptChannel(authorization.signal.id) else { throw AdministratorRequired() }
                        prompt = channel
                    } else { prompt = nil }
                    try process.run()
                    if let prompt, let authorizationListener, let item = args.last {
                        let kind: Kind = args.contains("--cask") ? .cask : .formula
                        let pid = process.processIdentifier
                        DispatchQueue.main.async { authorizationListener(.started(prompt,item:item,kind:kind,brewPID:pid)) }
                    }
                    defer {
                        if let prompt, let authorizationListener {
                            DispatchQueue.main.async { authorizationListener(.finished(prompt.id)) }
                        }
                    }
                    let group = DispatchGroup()
                    let out = Capture(), err = Capture()
                    let mutation = args.first == "update" || (args.first == "upgrade" && !args.contains("--dry-run"))
                    DispatchQueue.global(qos: .utility).async(group: group) {
                        err.drain(stderr.fileHandleForReading, cap: 65536, tail: true)
                    }
                    out.drain(stdout.fileHandleForReading, cap: mutation ? 65536 : 8 * 1024 * 1024, tail: mutation)
                    process.waitUntilExit()
                    group.wait()
                    try authorization?.finish()
                    if let error = out.error ?? err.error { throw error }
                    guard !out.exceeded else { throw SteinError(tr("Homebrew 輸出超過上限", "Homebrew output limit exceeded")) }
                    continuation.resume(returning: Output(code: process.terminationStatus, data: out.data,
                        errors: String(decoding: err.data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)))
                } catch { continuation.resume(throwing: error) }
            }
        }
        return result
    }
}

public struct Scan: Sendable {
    public var updates: [Update] = []
    public var checked: Set<String> = []
    public var manual = Set<String>()
    public var needsAuthorization = Set<String>()
    public var issues: [String] = []
    public init() {}
    mutating func merge(_ other: Scan) {
        updates += other.updates
        checked.formUnion(other.checked)
        issues += other.issues
    }
}

public struct Plan: Sendable {
    public let root: Update
    public let dependencies: [Update]
    // A Cask's installer can satisfy a requirement with an existing linked keg.
    public let mayStayInstalled: Set<String>
    public var changes: [Update] { [root] + dependencies }
    public var ids: Set<String> { Set(changes.map(\.id)) }
    public init(root: Update, dependencies: [Update], mayStayInstalled: Set<String> = []) {
        self.root = root
        self.dependencies = dependencies
        self.mayStayInstalled = mayStayInstalled
    }
}

public struct Homebrew: Sendable {
    let inventory: Inventory
    let process: Executing
    public init(inventory: Inventory, authorizationListener: AuthorizationListener? = nil) {
        self.inventory = inventory
        process = BrewProcess(binary: inventory.prefix.appendingPathComponent("bin/brew"),authorizationListener:authorizationListener)
    }
    init(inventory: Inventory, process: Executing) { self.inventory = inventory; self.process = process }

    public func check(_ monitored: [Item], refresh: Bool = true) async throws -> Scan {
        guard !monitored.isEmpty else { return Scan() }
        var combined = Scan()
        if refresh {
            let response = try await process.run(["update"])
            if response.code != 0 {
                combined.issues.append(tr("部分來源無法刷新，以下使用已取得的版本資訊。", "Some sources could not refresh. Using available metadata.") + "\n" + response.failure.message)
            }
        }
        var batches: [[Item]] = []
        for kind in Kind.allCases {
            let items = monitored.filter { $0.kind == kind }
            for i in stride(from: 0, to: items.count, by: 40) {
                batches.append(Array(items[i..<min(i + 40,items.count)]))
            }
        }
        let results = try await boundedMap(batches, brew: true) { batch in try await self.checkBatch(batch) }
        for result in results { combined.merge(result) }
        let requirements = try await authorization(in:combined.updates)
        if process.canAuthorize { combined.needsAuthorization = requirements.manual }
        else { combined.manual = requirements.manual }
        combined.issues += requirements.issues
        return combined
    }
    private struct Entry: Decodable {
        let name: String
        let installed_versions: [String]?
        let current_version: String?
        let pinned: Bool?
    }
    private struct Outdated: Decodable { let formulae: [Entry]; let casks: [Entry] }
    private func checkBatch(_ batch: [Item]) async throws -> Scan {
        guard let first = batch.first else { return Scan() }
        var args = ["outdated", "--json=v2", first.kind.option]
        if first.kind == .cask { args.append("--greedy") }
        if batch.contains(where: \.isHead) { args.append("--fetch-HEAD") }
        let response = try await process.run(args + batch.map(\.argument))
        let parsed = try? JSONDecoder().decode(Outdated.self, from: response.data)
        let entries = (parsed?.formulae ?? []) + (parsed?.casks ?? [])
        var scan = Scan()
        // Named outdated queries return 1 when updates exist, with valid JSON.
        if parsed == nil || !(response.code == 0 || (response.code == 1 && !entries.isEmpty))
            || response.errors.contains("Error:") {
            if batch.count > 1 {
                // Split a failed batch in the current worker so a bad tap cannot hide healthy targets.
                let mid = batch.count / 2
                scan = try await checkBatch(Array(batch.prefix(mid)))
                scan.merge(try await checkBatch(Array(batch.dropFirst(mid))))
            } else { scan.issues = [first.name + " · " + response.failure.message] }
            return scan
        }
        scan.checked = Set(batch.map(\.id))
        var seen = Set<String>()
        for entry in entries {
            guard let item = batch.first(where: { $0.argument == entry.name || $0.token == entry.name }) else {
                scan.checked = []
                scan.issues.append(tr("無法核對套件", "Unmatched package") + " · " + entry.name)
                continue
            }
            guard seen.insert(item.id).inserted else {
                throw SteinError(tr("來源回傳重複項目，已停止檢查。", "Duplicate entry in Homebrew response."))
            }
            if item.pinned || entry.pinned == true {
                scan.issues.append(item.name + tr(" 已鎖定版本", " is pinned"))
                scan.checked.remove(item.id)
            } else if let version = entry.current_version, !version.isEmpty {
                scan.updates.append(Update(item, version))
            } else {
                scan.checked.remove(item.id)
                scan.issues.append(item.name + tr(" 無法判斷版本", " · Unknown version"))
            }
        }
        return scan
    }
    private func arguments(_ item: Item, preview: Bool) -> [String] {
        var args = ["upgrade", item.kind.option]
        if preview { args.append("--dry-run") }
        if item.kind == .cask { args.append("--greedy") }
        if item.isHead { args.append("--fetch-HEAD") }
        return args + [item.argument]
    }
    func preview(_ update: Update, installed: [Item]) async throws -> Plan {
        let current = installed.first { $0.id == update.id } ?? update.item
        if !process.canAuthorize, try await needsTerminal(current) { throw AdministratorRequired() }
        let output = try await process.run(arguments(update.item, preview: true))
        guard output.code == 0 else { throw output.upgradeFailure }
        let plan = try Preview.parse(output.text + "\n" + output.errors, root: update, installed: installed)
        // Dependency previews share the outer bounded pool and consent boundary.
        for dep in plan.dependencies where dep.item.kind == .cask {
            if !process.canAuthorize, try await needsTerminal(dep.item) { throw AdministratorRequired() }
        }
        if update.item.kind == .cask {
            // A cask dry run may omit new dependencies and the formulae they affect.
            let missing = try await process.run(["deps", "--cask", "--missing", update.item.argument])
            guard missing.code == 0 else { throw missing.upgradeFailure }
            let declared = Set(plan.dependencies.flatMap { [$0.item.token, $0.item.argument] })
            let names = missing.text.split(whereSeparator: \.isWhitespace).map(String.init).filter { name in
                guard !declared.contains(name) else { return false }
                // deps --missing can also return outdated, already opt-linked formulae.
                return !installed.contains { item in
                    guard item.argument == name || item.token == name else { return false }
                    if item.kind == .cask { return true }
                    let link = inventory.prefix.appendingPathComponent("opt/" + item.token).resolvingSymlinksInPath()
                    return item.paths.contains { link.path.hasPrefix($0 + "/") }
                        && FileManager.default.fileExists(atPath: link.path)
                }
            }
            if !names.isEmpty {
                guard names.count <= 100, names.allSatisfy(Item.valid) else {
                    throw SteinError(tr("無法確認必要安裝範圍。", "Cannot verify the required installations."))
                }
                let extra = try await process.run(["install", "--dry-run", "--formula"] + names)
                guard extra.code == 0 else { throw extra.upgradeFailure }
                return try Preview.addInstallations(extra.text + "\n" + extra.errors, required: Set(names),
                                                    plan: plan, installed: installed)
            }
        }
        return plan
    }
    func apply(_ target: Update) async throws {
        let output = try await process.run(arguments(target.item, preview: false))
        guard output.code == 0 else { throw output.upgradeFailure }
    }
    func verify(_ change: Update, installed: [Item]) async throws {
        guard let current = installed.first(where: { $0.id == change.id }) else {
            throw SteinError(tr("找不到升級後的安裝紀錄", "Missing receipt after upgrade"))
        }
        if change.target != "latest" && change.target != "HEAD" && !change.target.isEmpty
            && current.version != change.target {
            throw SteinError(tr("升級後版本不符", "Version mismatch after upgrade") + " · \(current.version) / \(change.target)")
        }
        if current.kind == .cask {
            let apps = change.item.paths.filter { $0.hasSuffix(".app") }
            for path in apps {
                guard current.paths.contains(path), FileManager.default.fileExists(atPath: path),
                      let bundle = Bundle(url: URL(fileURLWithPath: path)), bundle.executableURL != nil else {
                    throw SteinError(tr("無法確認 App 路徑", "Cannot verify app path") + " · " + path)
                }
            }
        }
        let scan = try await check([current], refresh: false)
        guard scan.updates.isEmpty, scan.checked.contains(current.id) else {
            throw SteinError(scan.issues.first ?? tr("仍有更新，無法確認成功。", "Update still pending after upgrade."))
        }
    }
}

enum Preview {
    static let unsafe = SteinError(tr("升級預覽不完整或版本已改變，請重新檢查。", "Incomplete or changed upgrade plan. Check again."))
    static func parse(_ text: String, root: Update, installed: [Item]) throws -> Plan {
        guard !root.item.pinned else { throw unsafe }
        let result = try changes(text, root: root, installed: installed, supplemental: false)
        guard result.found else { throw unsafe }
        return Plan(root:root, dependencies:result.dependencies)
    }
    static func addInstallations(_ text: String, required: Set<String>, plan: Plan, installed: [Item]) throws -> Plan {
        let extra = try changes(text,root:plan.root,installed:installed,supplemental:true)
        let missing = required.subtracting(extra.dependencies.map(\.item.token))
        guard missing.isEmpty else {
            throw SteinError(unsafe.message + " · " + missing.sorted().joined(separator:", "))
        }
        var deps = plan.dependencies
        var optional = Set<String>()
        for update in extra.dependencies {
            if deps.contains(update) { continue }
            guard !deps.contains(where: { $0.id == update.id }) else { throw unsafe }
            deps.append(update)
            if !update.item.version.isEmpty { optional.insert(update.id) }
        }
        return Plan(root:plan.root,dependencies:deps,mayStayInstalled:optional)
    }
    private static func changes(_ text: String, root: Update, installed: [Item],
                                supplemental: Bool) throws -> (found: Bool, dependencies: [Update]) {
        var remaining = 0
        var mode = ""
        var dependencies: [Update] = []
        var found = false
        for row in text.split(whereSeparator: \.isNewline) {
            let line = String(row).trimmingCharacters(in: .whitespaces)
            let parts = line.split(whereSeparator: \.isWhitespace).map(String.init)
            if let start = line.range(of: "Would ") {
                guard remaining == 0 else { throw unsafe }
                let header = String(line[start.lowerBound...])
                let words = header.split(separator: " ")
                guard words.count >= 4, let count = Int(words[2]), count > 0,
                    ["upgrade", "install"].contains(String(words[1])) else { throw unsafe }
                remaining = count
                mode = String(words[1])
                continue
            }
            if line.hasPrefix("==>") || line.hasPrefix("✔") || line.hasPrefix("Warning:") { continue }
            guard remaining > 0 else {
                if line.contains(" -> ") || line.hasPrefix("Error:") { throw unsafe }
                continue
            }
            guard let name = parts.first else { continue }
            var changes: [(String, String)] = []
            if let arrow = parts.firstIndex(of: "->") {
                guard arrow >= 2, arrow + 1 < parts.count else { throw unsafe }
                changes = [(name,parts[arrow + 1])]
            } else if mode == "install" && root.item.kind == .cask && !supplemental {
                changes = parts.map { ($0, "") }
            } else if mode == "install" && parts.count >= 2 {
                changes = [(name,parts[1])]
            } else { throw unsafe }
            for (name, version) in changes {
                remaining -= 1
                guard remaining >= 0 else { throw unsafe }
                if !supplemental && (name == root.item.argument || name == root.item.token) {
                    guard !found, version == root.target || root.target == "HEAD" || root.target == "latest" else { throw unsafe }
                    found = true
                    continue
                }
                let matches = installed.filter { $0.argument == name || $0.token == name }
                let dep: Item
                if matches.count == 1 {
                    dep = matches[0]
                } else if matches.isEmpty && mode == "install" && Item.valid(name) {
                    dep = Item(prefix: root.item.prefix, token: name, version: "", requested: false)
                } else { throw unsafe }
                guard !dep.pinned, !dependencies.contains(where: { $0.id == dep.id }) else { throw unsafe }
                dependencies.append(Update(dep,version))
            }
        }
        guard remaining == 0 else { throw unsafe }
        return (found, dependencies)
    }
}
