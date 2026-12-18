import Foundation

/// Check the actual application directories, not just Launch Services registration strings.
public enum Installations {
    struct Copy {
        let path, identifier, fileID: String
        init?(_ url: URL) {
            guard url.isFileURL else { return nil }
            let root = url.resolvingSymlinksInPath().standardizedFileURL
            guard root.pathExtension.lowercased() == "app",
                  let attrs = try? FileManager.default.attributesOfItem(atPath:root.path),
                  let volume = attrs[.systemNumber] as? NSNumber,
                  let inode = attrs[.systemFileNumber] as? NSNumber,
                  let data = try? Data(contentsOf:root.appendingPathComponent("Contents/Info.plist")),
                  let info = try? PropertyListSerialization.propertyList(from:data,format:nil) as? [String:Any],
                  let id = info["CFBundleIdentifier"] as? String, !id.isEmpty,
                  let name = info["CFBundleExecutable"] as? String, !name.isEmpty, !name.contains("/"),
                  FileManager.default.isExecutableFile(atPath:root.appendingPathComponent("Contents/MacOS/" + name).path)
            else { return nil }
            identifier = id
            path = root.path
            fileID = "\(volume):\(inode)"
        }
    }

    static func distinct(_ urls: [URL], id: String) -> [String] {
        var seen = Set<String>()
        return urls.compactMap { url -> String? in
            guard let copy = Copy(url), copy.identifier == id, seen.insert(copy.fileID).inserted else { return nil }
            return copy.path
        }.sorted()
    }

    public static func conflicts(in items: [Item], running: [String:[URL]],
                                 registered: @escaping @MainActor @Sendable (String) -> [URL]) async throws -> [String:String] {
        let managed = items.filter { $0.paths.contains { $0.hasSuffix(".app") } }
        let results = try await boundedMap(managed) { item -> String? in
            let roots = item.paths.filter { $0.hasSuffix(".app") }.map { URL(fileURLWithPath:$0) }
            // Only primary bundles define installation identity. A receipt's quit list can include helpers.
            let ids = Set(roots.compactMap { Copy($0)?.identifier })
            for id in ids.sorted() {
                let candidates = await registered(id)
                let paths = distinct(roots + (running[id] ?? []) + candidates,id:id)
                guard paths.count > 1 else { continue }
                let list = paths.joined(separator:"\n")
                return tr("偵測到同一 App 的多份安裝，已停止更新。請先確認下列位置。",
                          "Multiple copies found. Update stopped. Check these locations first.")
                    + "\n" + id + "\n" + list
            }
            return nil
        }
        var warnings = [String:String]()
        for (item,warning) in zip(managed,results) { warnings[item.id] = warning }
        return warnings
    }
}
