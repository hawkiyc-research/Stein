import Foundation
import Darwin

enum WorkBudget {
    // Upper estimates per active worker, including a Ruby process and capture buffers.
    static func limit(brew: Bool) -> Int {
        let system = ProcessInfo.processInfo
        let cap = brew ? 2 : 6
        let requested = Int(system.environment["STEIN_WORKERS"] ?? "") ?? cap
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let code = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        let available = code == KERN_SUCCESS
            ? UInt64(stats.free_count + stats.inactive_count) * UInt64(vm_kernel_page_size)
            : system.physicalMemory / 8
        let mib = Int(min(available, system.physicalMemory / 2) >> 20)
        let memoryLimit = max(0, mib - 512) / (brew ? 768 : 32)
        let cpuLimit = system.activeProcessorCount / (brew ? 2 : 1)
        return max(1, min(requested, cap, cpuLimit, memoryLimit))
    }
}

func boundedMap<I: Sendable, O: Sendable>(_ input: [I], brew: Bool = false,
    _ body: @escaping @Sendable (I) async throws -> O) async throws -> [O] {
    guard !input.isEmpty else { return [] }
    let width = min(input.count, WorkBudget.limit(brew: brew))
    return try await withThrowingTaskGroup(of: (Int, O).self) { group in
        var output = [O?](repeating: nil, count: input.count)
        var next = 0
        func submit(_ index: Int) {
            group.addTask {
                try Task.checkCancellation()
                return (index, try await body(input[index]))
            }
        }
        while next < width { submit(next); next += 1 }
        while let (index, item) = try await group.next() {
            output[index] = item
            if next < input.count { submit(next); next += 1 }
        }
        return output.compactMap { $0 }
    }
}

public struct Inventory: Sendable {
    public let prefix: URL
    private typealias Object = [String: Any]
    public init(prefix: URL) { self.prefix = prefix }
    public static func locate() throws -> Inventory {
        #if STEIN_LAB
        guard let path = Bundle.main.object(forInfoDictionaryKey:"SteinLabPrefix") as? String,
              URL(fileURLWithPath:path).deletingLastPathComponent().deletingLastPathComponent().path == FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications").path,
              path.range(of:#"/stein-dual\.[a-zA-Z0-9]+/brew$"#,options:.regularExpression) != nil,
              let physical = realpath(path,nil) else { throw SteinError("Invalid lab prefix") }
        defer { free(physical) }
        guard String(cString:physical) == path else { throw SteinError("Unexpected lab symlink") }
        let paths = [path]
        #else
        let paths = ["/opt/homebrew", "/usr/local"]
        #endif
        for path in paths where FileManager.default.isExecutableFile(atPath: path + "/bin/brew") {
            return Inventory(prefix: URL(fileURLWithPath: path))
        }
        throw SteinError(tr("找不到 Homebrew。請確認已安裝 Homebrew。", "Homebrew was not found in a standard installation prefix."))
    }
    private func entries(_ folder: URL) throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey],
                                                   options: .skipsHiddenFiles)
    }
    private func roots() throws -> [(Kind, URL)] {
        var rows: [(Kind, URL)] = []
        for (kind, name) in [(Kind.formula, "Cellar"), (.cask, "Caskroom")] {
            let path = prefix.appendingPathComponent(name)
            guard FileManager.default.fileExists(atPath: path.path) else {
                if kind == .formula { throw SteinError(tr("無法讀取 Homebrew 套件目錄", "Cannot read the Homebrew Cellar")) }
                continue
            }
            for url in try entries(path) where try url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true {
                if Item.valid(url.lastPathComponent) { rows.append((kind, url)) }
            }
        }
        return rows
    }
    public func component(_ component: SteinComponent) throws -> Item {
        let root = prefix.appendingPathComponent("Caskroom/" + component.rawValue)
        let item = try receipt(.cask,root)
        guard item.component == component else { throw SteinError("Unexpected Stein tap") }
        return item
    }
    public func read() async throws -> [Item] {
        let initial = try roots()
        let items = try await boundedMap(initial) { pair in
            try self.receipt(pair.0, pair.1)
        }
        let final = try roots()
        guard Set(initial.map { $0.1 }) == Set(final.map { $0.1 }) else {
            throw SteinError(tr("安裝清單正在變動，請重試。", "Installations changed during the scan. Please retry."))
        }
        return Item.sorted(items)
    }
    private func receipt(_ kind: Kind, _ root: URL) throws -> Item {
        let name = root.lastPathComponent
        let fm = FileManager.default
        let versions = try entries(root).filter { $0.hasDirectoryPath || (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
        let opt = prefix.appendingPathComponent("opt/" + name).resolvingSymlinksInPath()
        let latest = versions.max { $0.lastPathComponent.compare($1.lastPathComponent, options: .numeric) == .orderedAscending }
        let current = kind == .formula ? versions.first(where: { $0.path == opt.path }) ?? latest : latest
        let folder = kind == .cask ? root.appendingPathComponent(".metadata") : current
        guard let url = folder?.appendingPathComponent("INSTALL_RECEIPT.json"),
              let receipt = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? Object else {
            throw SteinError(tr("無法確認安裝紀錄", "Missing receipt") + " · " + name)
        }
        let source = receipt["source"] as? Object
        let tap = (source?["tap"] as? String) ?? kind.standardTap
        let parts = tap.components(separatedBy: "/")
        guard parts.count == 2, parts.allSatisfy(Item.valid) else { throw SteinError("Invalid tap · " + name) }
        let version = (kind == .cask ? source?["version"] as? String : nil) ?? current?.lastPathComponent
        guard let version, !version.isEmpty else { throw SteinError("Missing version · " + name) }
        var dependencies = Set<String>()
        let runtime = receipt["runtime_dependencies"]
        let groups = runtime as? [String: [Object]] ?? ["formula": runtime as? [Object] ?? []]
        for (key, list) in groups {
            for dep in list {
                if let n = (dep["full_name"] ?? dep["name"] ?? dep["token"]) as? String {
                    dependencies.insert(key + ":" + String(n.split(separator: "/").last ?? ""))
                }
            }
        }
        var ids = Set<String>()
        var paths = Set([root.path])
        var display = name
        let artifacts = receipt["uninstall_artifacts"] as? [Object] ?? []
        if kind == .cask {
            let installed = root.appendingPathComponent(version)
            for artifact in artifacts {
                if let app = artifact["app"] as? [Any], let path = app.first as? String {
                    let appName = URL(fileURLWithPath: path).lastPathComponent
                    let link = installed.appendingPathComponent(path)
                    let actual = link.resolvingSymlinksInPath()
                    if display == name { display = (appName as NSString).deletingPathExtension }
                    if fm.fileExists(atPath: actual.path) {
                        paths.insert(actual.path)
                        if let bundle = Bundle(url: actual) {
                            if let id = bundle.bundleIdentifier { ids.insert(id) }
                            display = (bundle.infoDictionary?["CFBundleDisplayName"] as? String)
                                ?? (bundle.infoDictionary?["CFBundleName"] as? String) ?? display
                        }
                    }
                }
                for action in artifact["uninstall"] as? [Object] ?? [] {
                    if let id = action["quit"] as? String { ids.insert(id) }
                    if let list = action["quit"] as? [String] { ids.formUnion(list) }
                }
            }
            if fm.fileExists(atPath: installed.path) {
                for link in try entries(installed) where link.pathExtension == "app" {
                    paths.insert(link.resolvingSymlinksInPath().path)
                    if display == name { display = link.deletingPathExtension().lastPathComponent }
                }
            }
        }
        let pinnedDir = kind == .formula ? "pinned" : "pinned_casks"
        return Item(prefix: prefix.path, kind: kind, token: name, tap: tap, name: display, version: version,
                    requested: receipt["installed_on_request"] as? Bool, dependencies: dependencies,
                    paths: paths.sorted(), bundleIDs: ids,
                    pinned: fm.fileExists(atPath: prefix.appendingPathComponent("var/homebrew/" + pinnedDir + "/" + name).path),
                    elevatedRemoval: kind == .cask && ManualUpdate.elevatedRemoval(artifacts))
    }
}

public extension Item {
    var dependencyKey: String { kind.rawValue + ":" + token }
}
