import Foundation

/// A single selection and reminder key, with separate Homebrew receipts and versions.
public enum SteinComponent: String, CaseIterable, Sendable {
    case application = "stein", updater = "stein-updater"
    public static let tap = "hawkiyc-research/tap"
    public var name: String { self == .application ? "Stein" : "SteinUpdater" }
    public var displayName: String {
        #if STEIN_LAB
        name + "SignedLab"
        #else
        name
        #endif
    }
    public var identifier: String {
        #if STEIN_LAB
        // Derive a fresh, reproducible identity for each isolated Homebrew prefix.
        let path = Bundle.main.object(forInfoDictionaryKey:"SteinLabPrefix") as? String ?? ""
        let root = URL(fileURLWithPath:path).deletingLastPathComponent().lastPathComponent
        return "app.stein.lab." + root.replacingOccurrences(of:".",with:"-") + "." + name
        #else
        "app.stein." + name
        #endif
    }
    public func id(in prefix: String) -> String { [prefix,"cask",Self.tap,rawValue].joined(separator:"|") }
    public static func productID(_ id: String) -> String {
        let suffix = "|cask|" + tap + "|stein-updater"
        return id.hasSuffix(suffix) ? String(id.dropLast("-updater".count)) : id
    }
    public static func rows(_ items: [Item]) -> [Item] {
        items.filter { $0.component != .updater }
    }
    public static func order(_ updates: [Update]) -> [Update] {
        updates.filter { $0.item.component == nil } +
        updates.filter { $0.item.component == .updater } +
        updates.filter { $0.item.component == .application }
    }
    static func validTarget(_ change: Update) -> Bool {
        let pattern = #"\A(?:0|[1-9][0-9]{0,8})(?:\.(?:0|[1-9][0-9]{0,8})){2}\z"#
        return [change.target,change.item.version].allSatisfy {
            $0.range(of:pattern,options:.regularExpression) != nil
        } && change.target.compare(change.item.version,options:.numeric) == .orderedDescending
    }
    public static func paired(_ components: [Update]) throws {
        guard (1...2).contains(components.count),
              Set(components.map(\.id)).count == components.count,
              Set(components.map(\.item.prefix)).count == 1,
              components.allSatisfy({ $0.item.component != nil && !$0.item.pinned && validTarget($0) }) else {
            throw SteinError(tr("Stein 元件、更新版本或鎖定狀態有變，請重新檢查。",
                                "Check the Stein components, update versions and pins again."))
        }
    }
}

public extension Item {
    var component: SteinComponent? {
        guard kind == .cask, tap == SteinComponent.tap else { return nil }
        return SteinComponent(rawValue:token)
    }
    var productID: String { component == .updater ? SteinComponent.application.id(in:prefix) : id }
    var reservedForHandoff: Bool {
        component != nil || SteinComponent.allCases.contains { entry in
            bundleIDs.contains(entry.identifier) ||
            paths.contains { $0.hasSuffix("/" + entry.name + ".app") }
        }
    }
}

public struct ProductRow: Identifiable {
    public var id: String { item.id }
    public let item: Item
    public let updater: Item?
    public let latest: String?
    public let updaterLatest: String?
    public static func rows(_ inventory: [Item], updates: [Update]? = nil) -> [ProductRow] {
        let updatesByID = Dictionary(grouping: updates ?? [], by: \.id)
        let children = Dictionary(grouping: inventory.filter { $0.component == .updater }, by: \.productID)
        let byID = Dictionary(inventory.map { ($0.id,$0) },uniquingKeysWith:{ item,_ in item })
        let list = updates?.map { byID[$0.item.productID] ?? $0.item } ?? inventory
        var seen = Set<String>()
        return list.compactMap { main in
            guard main.component != .updater, seen.insert(main.id).inserted else { return nil }
            let child = children[main.id]?.first
            return ProductRow(item:main, updater:child, latest:updatesByID[main.id]?.first?.target,
                              updaterLatest:child.flatMap { updatesByID[$0.id]?.first?.target })
        }
    }
}
