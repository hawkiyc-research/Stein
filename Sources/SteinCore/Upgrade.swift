import Foundation

public enum UpdateStatus: Codable, Equatable, Sendable {
    case preparing, waiting, working, verified, deferred, nextVersion, protected, manual, failed(String)
    public var failure: String? { if case .failed(let text) = self { return text }; return nil }
    public var title: String {
        switch self {
        case .preparing: return tr("檢查相依套件", "Checking dependencies")
        case .waiting: return tr("等待關閉", "Waiting for exit")
        case .working: return tr("正在更新", "Updating")
        case .verified: return tr("更新完成", "Updated")
        case .deferred: return tr("24 小時後提醒", "Remind in 24 hours")
        case .nextVersion: return tr("下一版本提醒", "Next version")
        case .protected: return tr("維持原版本", "Unchanged")
        case .manual: return tr("需要 sudo 權限", "Requires sudo")
        case .failed: return tr("更新失敗", "Failed")
        }
    }
}

public struct BatchResult: Codable, Sendable {
    public private(set) var pendingReopens: [ReopenRequest] = []
    public internal(set) var states: [String: UpdateStatus] = [:]
    public internal(set) var updates: [String: Update] = [:]
    public internal(set) var parents: [String: Set<String>] = [:]
    public internal(set) var order: [String] = []
    public internal(set) var notices: [String:String] = [:]
    public internal(set) var reopening = false
    var authorizedRoots = Set<String>()
    public init() {}
    public func ids(_ status: UpdateStatus) -> Set<String> {
        Set(states.compactMap { $0.value == status ? $0.key : nil })
    }
    public var needsAttention: Bool { !failures.isEmpty || states.values.contains(.manual) }
    public var failures: [Update] {
        order.compactMap { states[$0]?.failure == nil ? nil : updates[$0] }
    }
    package mutating func record(_ update: Update, _ status: UpdateStatus) {
        if updates[update.id] == nil { order.append(update.id) }
        updates[update.id] = update
        states[update.id] = status
    }
    package mutating func queue(_ requests: [ReopenRequest]) { pendingReopens += requests }
    @MainActor public mutating func restore(using ui: Interaction) async {
        guard !pendingReopens.isEmpty else { return }
        let requests = pendingReopens
        pendingReopens.removeAll()
        reopening = true
        ui.progress(self)
        for (id,warning) in await ui.reopen(requests) {
            notices[id] = [notices[id],warning].compactMap { $0 }.joined(separator:"\n")
        }
        reopening = false
        ui.progress(self)
    }
    public func saveDecisions(to preferences: inout Preferences, candidates: [Update],
                              previous: BatchResult = BatchResult(), now: Date = Date()) {
        // A retry must not restart an unrelated item's 24-hour clock or version baseline.
        let unfinished = Set(updates.values.filter { states[$0.id] != .verified }.map { $0.item.productID })
        preferences.clear(ids(.verified).filter { !unfinished.contains(SteinComponent.productID($0)) })
        preferences.deferUpdates(ids(.deferred).subtracting(previous.ids(.deferred)),
                                 until: .day, candidates: candidates, now: now)
        preferences.deferUpdates(ids(.nextVersion).subtracting(previous.ids(.nextVersion)),
                                 until: .version, candidates: candidates, now: now)
    }
    #if DEBUG
    public static func example(_ rows: [(Update, UpdateStatus)], parents: [String: Set<String>] = [:]) -> BatchResult {
        var sample = BatchResult()
        sample.parents = parents
        for (update, status) in rows { sample.record(update, status) }
        return sample
    }
    #endif
}

public enum ExitChoice {
    case later, quit(QuitApproval), keepSessions
}
public enum ExitOutcome: Equatable {
    case stopped, closed(ClosedApp), keepSessions, timedOut, refused, blocked(String)

    case residual(ClosedApp, String)

    public static func remaining(_ names: Set<String>, timedOut: Bool, mainExited: Bool = false) -> ExitOutcome {
        guard !names.isEmpty else { return timedOut ? .timedOut : .refused }
        let detail = names.sorted().joined(separator:"\n")
        let reason = timedOut ? tr("關閉逾時。", "Quit timed out. ") : ""
        let message = mainExited
            ? tr("主程式已退出，以下子程序仍在執行。請正常結束後重試。",
                 "The main app quit, but these processes are still running. Quit them normally and retry.")
            : tr("以下程序仍在執行。請正常結束後重試。","These processes are still running. Quit them normally and retry.")
        return .blocked(reason + message + "\n" + detail)
    }

    public var message: String {
        switch self {
        case .timedOut: return tr("\(Policy.quitTimeoutText) 秒內未能確認程式已退出，請檢查背景程序或未完成的操作。",
                                  "Exit was not confirmed in \(Policy.quitTimeoutText) seconds. Check background processes or pending work.")
        case .blocked(let reason), .residual(_,let reason): return reason
        case .refused: return tr("無法安全關閉，請手動關閉再重試。", "Unable to quit safely. Close the app and retry.")
        case .keepSessions: return AppSessions.caution
        case .stopped, .closed: return ""
        }
    }
}

@MainActor public protocol Interaction: AnyObject {
    func installationConflicts(in items: [Item]) async throws -> [String:String]
    func running(in installed: [Item]) async throws -> Set<String>
    func allow(_ dependency: Update, for roots: [Update]) async -> Bool
    func choices(for items: [Item], needed: @escaping @MainActor (Set<String>) -> Set<String>) async -> [String: ExitChoice]
    func quit(_ item: Item, approved: QuitApproval) async -> ExitOutcome
    func reopen(_ requests: [ReopenRequest]) async -> [String:String]
    func progress(_ state: BatchResult)
}

protocol UpgradeService: Sendable {
    func read() async throws -> [Item]
    func preview(_ update: Update, installed: [Item]) async throws -> Plan
    func apply(_ target: Update) async throws
    func verify(_ change: Update, installed: [Item]) async throws
}
extension Homebrew: UpgradeService {
    func read() async throws -> [Item] { try await inventory.read() }
}

struct DependencyGraph {
    let direct: [String: Set<String>]
    init(_ installed: [Item]) {
        let names = Dictionary(grouping: installed, by: \.dependencyKey)
        direct = Dictionary(uniqueKeysWithValues: installed.map { item in
            (item.id, Set(item.dependencies.flatMap { (names[$0] ?? []).map(\.id) }))
        })
    }
    func protected(by running: Set<String>) -> Set<String> {
        var protected = running
        var stack = Array(running)
        while let item = stack.popLast() {
            for next in direct[item] ?? [] where protected.insert(next).inserted { stack.append(next) }
        }
        return protected
    }
}

@MainActor public final class Upgrade {
    private let service: UpgradeService
    private let ui: Interaction
    private var result: BatchResult
    private var plans: [Plan] = []
    private var installed: [Item] = []
    private var blocked = Set<String>()
    private var timedOut = Set<String>()
    private var monitored = Set<String>()
    private var closed: [(Item,ClosedApp)] = []

    public init(brew: Homebrew, ui: Interaction, prior: BatchResult = BatchResult()) {
        service = brew; self.ui = ui; result = prior
    }
    init(service: UpgradeService, ui: Interaction, prior: BatchResult = BatchResult()) {
        self.service = service; self.ui = ui; result = prior
    }
    private func set(_ update: Update, _ status: UpdateStatus) {
        result.record(update,status)
        ui.progress(result)
    }
    private func report(_ error: Error, for target: Update) {
        set(target, error is AdministratorRequired ? .manual : .failed(error.localizedDescription))
    }
    private func excludeDuplicates() async throws {
        guard !plans.isEmpty else { return }
        let changing = Set(plans.flatMap(\.ids))
        let conflicts = try await ui.installationConflicts(in:installed.filter { changing.contains($0.id) })
        guard !conflicts.isEmpty else { return }
        let affected = plans.filter { !$0.ids.isDisjoint(with:conflicts.keys) }
        plans.removeAll { !$0.ids.isDisjoint(with:conflicts.keys) }
        for plan in affected {
            let reasons = plan.changes.compactMap { conflicts[$0.id] }
            set(plan.root,.failed(reasons.joined(separator:"\n")))
        }
    }
    private func refresh() async throws -> Set<String> {
        installed = try await service.read()
        try await excludeDuplicates()
        return try await ui.running(in: installed)
    }
    // Resolve the transitive set repeatedly: removing one plan can leave an
    // additional running consumer that must now keep its dependencies intact.
    private func protect(_ running: Set<String>, allowQuit: Bool) {
        let graph = DependencyGraph(installed)
        while !plans.isEmpty {
            let mayQuit = allowQuit ? Set(plans.flatMap { $0.ids }) : []
            let held = graph.protected(by: running.subtracting(mayQuit).union(blocked))
            let affected = plans.filter { !$0.ids.isDisjoint(with: held) }
            guard !affected.isEmpty else { break }
            plans.removeAll { !$0.ids.isDisjoint(with: held) }
            for p in affected {
                if timedOut.contains(p.root.id) { continue }
                set(p.root, .deferred)
                if running.contains(p.root.id) { blocked.insert(p.root.id) }
                for change in p.dependencies where held.contains(change.id)
                    && result.states[change.id]?.failure == nil && result.states[change.id] != .deferred {
                    if result.states[change.id] != .nextVersion && result.states[change.id] != .manual {
                        set(change, .protected)
                    }
                }
            }
        }
    }
    private func prepare(_ selected: [Update]) async throws {
        for target in selected {
            result.notices[target.id] = nil
            set(target,.preparing)
        }
        let running = try await refresh()
        let items = installed
        let service = self.service
        let roots = result.authorizedRoots
        let prepared = try await boundedMap(selected, brew: true) { target -> Result<Plan?,Error> in
            do {
                // A retry can verify partial installs, but cannot promote a dependency
                // to an independent upgrade the user never selected.
                let receipt = items.first(where: { $0.id == target.id })
                if !roots.contains(target.id) ||
                    (receipt?.version != target.item.version && receipt?.version == target.target) {
                    try await service.verify(target, installed: items)
                    return .success(nil)
                }
                guard receipt?.version == target.item.version else {
                    throw SteinError(tr("安裝版本已變更，請重新檢查。", "Installation changed. Check again."))
                }
                let preview = try await service.preview(target, installed: items)
                guard !preview.changes.contains(where: { $0.item.reservedForHandoff }) else {
                    throw SteinError(tr("需要由 Stein 安全交接更新。","Stein requires a separate handoff."))
                }
                return .success(preview)
            } catch { return .failure(error) }
        }
        for (target, preview) in zip(selected, prepared) {
            switch preview {
            case .failure(let error): report(error,for:target)
            case .success(nil): set(target, .verified)
            case .success(.some(let plan)):
                plans.append(plan)
                for dep in plan.dependencies {
                    result.parents[dep.id, default: []].insert(target.item.name)
                    if result.states[dep.id] == nil { set(dep, .preparing) }
                }
            }
        }
        try await excludeDuplicates()
        protect(running, allowQuit: true)
        var asked = Set<String>()
        for dep in plans.flatMap(\.dependencies) where !monitored.contains(dep.id) && asked.insert(dep.id).inserted {
            let linked = plans.filter { $0.ids.contains(dep.id) }
            guard !linked.isEmpty else { continue }
            guard await ui.allow(dep, for: linked.map(\.root)) else {
                plans.removeAll { $0.ids.contains(dep.id) }
                set(dep, .protected)
                for plan in linked { set(plan.root, .nextVersion) }
                protect(running, allowQuit: true)
                continue
            }
        }
    }
    private func requiredForQuit(_ running: Set<String>, declined: Set<String>) -> Set<String> {
        let graph = DependencyGraph(installed)
        var pending = plans
        while true {
            let changes = Set(pending.flatMap { $0.ids })
            let held = graph.protected(by: running.subtracting(changes).union(declined).union(blocked))
            let next = pending.filter { $0.ids.isDisjoint(with: held) }
            if next.count == pending.count { return changes.intersection(running) }
            pending = next
        }
    }
    private func stopConsumers() async throws {
        let running = try await refresh()
        protect(running, allowQuit: true)
        let changing = Set(plans.flatMap { $0.ids })
        let items = installed.filter { running.contains($0.id) && changing.contains($0.id) }
        guard !items.isEmpty else { return }
        let answers = await ui.choices(for: items) { declined in
            self.requiredForQuit(running, declined: declined)
        }
        for item in items {
            if case .quit = answers[item.id] { continue }
            if case .keepSessions = answers[item.id] { result.notices[item.id] = AppSessions.caution }
            blocked.insert(item.id)
        }
        protect(try await refresh(), allowQuit: true)
        // Recompute after every decision before asking another app to stop.
        for item in items where plans.contains(where: { $0.ids.contains(item.id) }) {
            guard let update = result.updates[item.id], case .quit(let approved) = answers[item.id] else { continue }
            set(update, .waiting)
            let action = await ui.quit(item, approved:approved)
            switch action {
            case .stopped: set(update, .preparing)
            case .closed(let app):
                closed.append((item,app))
                set(update, .preparing)
            case .keepSessions:
                blocked.insert(item.id)
                result.notices[item.id] = action.message
                protect(try await refresh(), allowQuit:true)
            case .timedOut, .refused, .blocked, .residual:
                if case .residual(let app,_) = action { closed.append((item,app)) }
                blocked.insert(item.id)
                timedOut.insert(item.id)
                let message = action.message
                if plans.contains(where: { $0.root.id == item.id }) { set(update, .failed(message)) }
                else {
                    let linked = plans.filter { $0.ids.contains(item.id) }
                    for p in linked { set(p.root, .failed(item.name + " · " + message)); timedOut.insert(p.root.id) }
                    set(update, .protected)
                }
                protect(try await refresh(), allowQuit: true)
            }
        }
    }
    private func execute() async throws {
        while !plans.isEmpty {
            try Task.checkCancellation()
            protect(try await refresh(), allowQuit: false)
            guard let plan = plans.first else { break }
            let target = plan.root
            if result.states[target.id] == .verified { plans.removeFirst(); continue }
            do {
                let next = try await service.preview(target, installed: installed)
                guard next.root == target, Set(next.dependencies).isSubset(of: Set(plan.dependencies)) else {
                    throw SteinError(tr("相依項目已變更，請重試以重新確認。", "Dependencies changed. Retry to review."))
                }
                plans[0] = next
                let snapshot = installed
                protect(try await refresh(), allowQuit: false)
                guard plans.first?.root.id == target.id else { continue }
                guard snapshot == installed else {
                    throw SteinError(tr("安裝紀錄已變更，請重試。", "Installations changed. Retry."))
                }
                plans.removeFirst()
                set(target, .working)
                for dep in next.dependencies { set(dep, .working) }
                try await service.apply(target)
                let after = try await service.read()
                for dep in next.dependencies {
                    if next.mayStayInstalled.contains(dep.id), after.contains(dep.item) {
                        set(dep, .protected)
                        continue
                    }
                    try await service.verify(dep, installed: after)
                    set(dep, .verified)
                }
                try await service.verify(target, installed: after)
                set(target, .verified)
            } catch {
                if plans.first?.root.id == target.id { plans.removeFirst() }
                // A download failure after exit never marks the shared library as busy.
                // Re-read receipts on the next iteration, including partial installs.
                let afterAttempt = try? await service.read()
                if error is AuthorizationCancelled {
                    let current = afterAttempt?.first { $0.id == target.id }
                    let missing = current == nil || !target.item.paths.filter { $0.hasSuffix(".app") }
                        .allSatisfy { current?.paths.contains($0) == true && FileManager.default.fileExists(atPath:$0) }
                    let note = missing
                        ? tr("已取消授權，無法確認原安裝仍完整。請檢查安裝狀態。",
                             "Authorization cancelled. The original installation could not be confirmed. Check the installation.")
                        : tr("已取消授權。Homebrew 可能已變更舊版或相依套件，請檢查安裝狀態。",
                             "Authorization cancelled. Homebrew may have changed the previous version or dependencies. Check the installation.")
                    result.notices[target.id] = note
                    set(target,.deferred)
                    // Never implicitly retry the cancelled item through a later dependency.
                    let linked = plans.filter { $0.ids.contains(target.id) }
                    plans.removeAll { $0.ids.contains(target.id) }
                    for other in linked { set(other.root,.deferred) }
                } else { report(error,for:target) }
                if let after = afterAttempt {
                    for dep in plan.dependencies where result.states[dep.id] == .working {
                        if let observed = after.first(where: { $0.id == dep.id }), observed.version != dep.item.version {
                            do { try await service.verify(dep, installed: after); set(dep, .verified) }
                            catch { set(dep, .failed(error.localizedDescription)) }
                        } else { set(dep, .protected) }
                    }
                }
            }
        }
    }
    public func run(_ selected: [Update], monitored: Set<String>, holdReopens: Bool = false) async -> BatchResult {
        guard !selected.isEmpty else { return result }
        self.monitored = monitored
        if result.order.isEmpty { result.authorizedRoots = Set(selected.map(\.id)).intersection(monitored) }
        do {
            try await prepare(selected)
            if !plans.isEmpty { try await stopConsumers() }
            try await execute()
        } catch {
            for item in selected where [.preparing,.waiting,.working].contains(result.states[item.id]) {
                set(item, .failed(error.localizedDescription))
            }
        }
        for id in result.order {
            if let item = result.updates[id], [.preparing,.waiting,.working].contains(result.states[id]) {
                set(item, .protected)
            }
        }
        // Only this attempt owns these exits. Never carry a launch request into a retry.
        if !closed.isEmpty {
            let requests = closed.map { item, app in
                ReopenRequest(item:item, original:app, upgraded:result.states[item.id] == .verified)
            }
            closed.removeAll()
            result.queue(requests)
            if !holdReopens { var finished = result; await finished.restore(using:ui); result = finished }
        }
        return result
    }
}
