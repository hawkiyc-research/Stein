import Foundation

/// A single selection and reminder key, with separate Homebrew receipts and versions.
public enum SteinComponent: String, CaseIterable, Sendable {
    case application = "stein", updater = "stein-updater"
    public static let tap = "hawkiyc-research/tap"
    public var name: String { self == .application ? "Stein" : "SteinUpdater" }
    public var displayName: String {
        #if STEIN_LAB
        name + "Lab"
        #else
        name
        #endif
    }
    public var identifier: String {
        #if STEIN_LAB
        "app.stein.lab." + name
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
    public static func paired(_ components: [Update]) throws {
        guard Set(components.map(\.id)).count == components.count,
              Set(components.map(\.item.prefix)).count <= 1,
              components.allSatisfy({ $0.item.component != nil && !$0.item.pinned }),
              Set(components.map(\.target)).count <= 1 else {
            throw SteinError(tr("Stein 版本不一致或已鎖定，請重新檢查。",
                                "Inconsistent or pinned Stein components. Check again."))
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
