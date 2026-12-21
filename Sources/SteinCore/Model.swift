import Foundation
import os

public enum Kind: String, Codable, CaseIterable, Sendable {
    case formula, cask
    public var option: String { "--" + rawValue }
    var standardTap: String { self == .formula ? "homebrew/core" : "homebrew/cask" }
}

public struct Item: Codable, Hashable, Identifiable, Sendable {
    public let prefix: String
    public let kind: Kind
    public let token, tap, name, version: String
    public let requested: Bool?
    public let dependencies: Set<String>
    public let paths: [String]
    public let bundleIDs: Set<String>
    public let pinned: Bool
    let elevatedRemoval: Bool

    public init(prefix: String = "/opt/homebrew", kind: Kind = .formula, token: String,
                tap: String? = nil, name: String? = nil, version: String, requested: Bool? = true,
                dependencies: Set<String> = [], paths: [String] = [], bundleIDs: Set<String> = [],
                pinned: Bool = false, elevatedRemoval: Bool = false) {
        self.prefix = prefix
        self.kind = kind
        self.token = token
        self.tap = tap ?? kind.standardTap
        self.name = name ?? token
        self.version = version
        self.requested = requested
        self.dependencies = dependencies
        self.paths = paths
        self.bundleIDs = bundleIDs
        self.pinned = pinned
        self.elevatedRemoval = elevatedRemoval
    }

    public var id: String { [prefix, kind.rawValue, tap, token].joined(separator: "|") }
    public var argument: String { tap == kind.standardTap ? token : tap + "/" + token }
    public var isHead: Bool { version.hasPrefix("HEAD") }
    public var group: Int { kind == .cask ? 0 : requested == true ? 1 : requested == false ? 2 : 3 }
    public static func valid(_ value: String) -> Bool {
        value.range(of: #"^[a-zA-Z0-9_][a-zA-Z0-9@+._-]*$"#, options: .regularExpression) != nil
            && !value.contains("\n")
    }
    public static func sorted(_ list: [Item]) -> [Item] {
        list.sorted { $0.group != $1.group ? $0.group < $1.group :
            $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}

public struct Update: Codable, Hashable, Identifiable, Sendable {
    public let item: Item
    public let target: String
    public var id: String { item.id }
    public init(_ item: Item, _ target: String) { self.item = item; self.target = target }
}

public struct SteinError: LocalizedError, Sendable {
    public let message: String
    public init(_ text: String) { message = text }
    public var errorDescription: String? { message }
}

public enum Language: String, CaseIterable, Sendable {
    case english, traditionalChinese, system

    public var title: String {
        switch self {
        case .english: return "English"
        case .traditionalChinese: return "繁體中文"
        case .system: return tr("跟隨系統", "Follow System")
        }
    }

    public static func chinese(_ preferred: String) -> Bool {
        preferred.split(whereSeparator: { $0 == "-" || $0 == "_" }).first?.lowercased() == "zh"
    }

    public func usesChinese(preferred: String) -> Bool {
        switch self {
        case .english: return false
        case .traditionalChinese: return true
        case .system: return Self.chinese(preferred)
        }
    }

    // Both AppKit and background Homebrew tasks produce localized messages.
    private static let active = OSAllocatedUnfairLock(initialState: chinese(Locale.preferredLanguages.first ?? "en"))
    public static var isChinese: Bool { active.withLock { $0 } }

    public func apply() {
        let chinese = usesChinese(preferred: Locale.preferredLanguages.first ?? "en")
        Self.active.withLock { $0 = chinese }
    }
}

public func tr(_ zh: String, _ en: String) -> String { Language.isChinese ? zh : en }

public enum Policy {
    public static let day: TimeInterval = 24 * 3600
    public static let quitTimeout: TimeInterval = 90
    public static let quitTimeoutText = String(Int(quitTimeout))
    public static let retryDelay: TimeInterval = 15 * 60
}

public enum Reminder: Int, CaseIterable, Sendable {
    case hour, tonight, day, version
    public var title: String {
        switch self {
        case .hour: return tr("一小時後提醒我", "Remind me in 1 hour")
        case .tonight: return tr("今天晚上 (20:00) 提醒我", "Remind me tonight (20:00)")
        case .day: return tr("24 小時後提醒我", "Remind me in 24 hours")
        case .version: return tr("下一版本更新時提醒我", "Remind me when a new version is available")
        }
    }
    public func deadline(at now: Date, calendar: Calendar = .current) -> Date? {
        switch self {
        case .hour: return now.addingTimeInterval(3600)
        case .tonight:
            guard let date = calendar.date(bySettingHour: 20, minute: 0, second: 0, of: now),
                  calendar.isDate(date, inSameDayAs: now), date > now else { return nil }
            return date
        case .day: return now.addingTimeInterval(Policy.day)
        case .version: return nil
        }
    }
}

public struct Preferences: Codable, Equatable, Sendable {
    // nil means unfinished setup. An empty set means explicitly paused.
    public private(set) var monitored: Set<String>?
    public private(set) var known: Set<String> = []
    public private(set) var deadlines: [String: Date] = [:]
    public private(set) var waitingForVersion: Set<String> = []
    public private(set) var baseline: [String: String] = [:]
    public var enabled: Bool { monitored?.isEmpty == false }
    public var configured: Bool { monitored != nil }
    public var nextDeadline: Date? { enabled ? deadlines.values.min() : nil }
    public init() {}
    public mutating func groupComponents() {
        // Preserve the old main-app choice. A formerly independent updater must never opt the user in.
        known = known.filter { SteinComponent.productID($0) == $0 }
        monitored = monitored?.filter { SteinComponent.productID($0) == $0 }
        prune()
    }
    public mutating func confirm(_ items: [Item], selection: Set<String>) {
        known = Set(SteinComponent.rows(items).map(\.id))
        monitored = Set(selection.map(SteinComponent.productID)).intersection(known)
        prune()
    }
    public func newItems(in items: [Item]) -> [Item] {
        guard enabled else { return [] }
        return SteinComponent.rows(items).filter { !known.contains($0.id) }
    }
    public mutating func record(_ item: Item, monitor: Bool) {
        guard enabled, item.component != .updater else { return }
        known.insert(item.id)
        if monitor { monitored?.insert(item.id) }
    }
    // Only reconcile a complete, successful inventory after resolving all new items.
    public mutating func reconcile(_ items: [Item]) {
        guard enabled else { return }
        let installed = Set(SteinComponent.rows(items).map(\.id))
        known.formIntersection(installed)
        monitored?.formIntersection(installed)
        prune()
    }
    private mutating func prune() {
        let keep = monitored ?? []
        deadlines = deadlines.filter { keep.contains($0.key) }
        waitingForVersion.formIntersection(keep)
        baseline = baseline.filter { keep.contains(SteinComponent.productID($0.key)) }
        if waitingForVersion.isEmpty { baseline.removeAll() }
    }
    public mutating func clear(_ ids: Set<String>) {
        for id in ids.map(SteinComponent.productID) { deadlines[id] = nil; waitingForVersion.remove(id) }
        if waitingForVersion.isEmpty { baseline.removeAll() }
    }
    public mutating func deferUpdates(_ ids: Set<String>, until option: Reminder,
                                      candidates: [Update], now: Date = Date(), calendar: Calendar = .current) {
        let affected = Set(ids.map(SteinComponent.productID)).intersection(monitored ?? [])
        guard !affected.isEmpty else { return }
        clear(affected)
        if option == .version {
            waitingForVersion.formUnion(affected)
            baseline = Dictionary(uniqueKeysWithValues: candidates.filter { monitored?.contains($0.item.productID) == true }.map { ($0.id, $0.target) })
        } else {
            let date = option.deadline(at: now, calendar: calendar) ?? now.addingTimeInterval(Policy.day)
            for id in affected { deadlines[id] = date }
        }
    }
    public func visible(_ candidates: [Update], manual: Bool, now: Date = Date()) -> [Update] {
        let eligible = candidates.filter { monitored?.contains($0.item.productID) == true }
        if manual { return eligible }
        let due = eligible.filter { (deadlines[$0.item.productID] ?? .distantPast) <= now }
        let changed = due.contains { update in
            guard let previous = baseline[update.id] else { return true }
            return previous != update.target && update.target != "latest"
                && update.target.compare(previous, options: .numeric) != .orderedAscending
        }
        return due.filter { !waitingForVersion.contains($0.item.productID) || changed }
    }
    public mutating func removeResolved(checked: Set<String>, outstanding: [Update]) {
        var resolved = checked.subtracting(outstanding.map(\.id))
        // An absent or failed second lookup cannot resolve the whole product.
        let outstandingProducts = Set(outstanding.map { $0.item.productID })
        resolved = resolved.filter { id in
            let product = SteinComponent.productID(id)
            guard !outstandingProducts.contains(product) else { return false }
            guard product.hasSuffix("|cask|" + SteinComponent.tap + "|stein") else { return true }
            return checked.contains(product) && checked.contains(product + "-updater")
        }
        clear(resolved)
        for id in resolved { baseline[id] = nil }
    }
}

public struct PreferenceFile {
    public let url: URL
    public init(url: URL) { self.url = url }
    public func load() throws -> Preferences {
        guard FileManager.default.fileExists(atPath: url.path) else { return Preferences() }
        return try JSONDecoder().decode(Preferences.self, from: Data(contentsOf: url))
    }
    public func save(_ value: Preferences) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(value).write(to: url, options: .atomic)
    }
}
