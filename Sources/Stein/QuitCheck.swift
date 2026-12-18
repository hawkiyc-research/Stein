import Foundation
import SteinCore

/// A partial observation never grants permission to quit a process or start an upgrade.
enum QuitCheck: String {
    case confirmed, exiting, changed, unreadable, cancelled

    static func evaluate(_ approval: QuitApproval, item: Item, requested: Set<AppInstance>,
                         apps: [AppInstance], live: [Int32:Date], unreadable: Set<Int32>) -> Self {
        // AppKit can still report an app after the kernel stops exposing its start time.
        // Only a matching owner that received a quit request can justify a fresh read.
        let exiting = requested.intersection(approval.owners)
        // A terminated NSRunningApplication can also lose its URLs or identifier.
        // Missing fields permit waiting only. Conflicting fields always veto the request.
        var pending = !unreadable.isEmpty
        guard unreadable.isSubset(of:Set(exiting.map(\.pid))) else { return .unreadable }
        var identified = [AppInstance]()
        for row in apps where item.helperHost(for:row.path) == nil {
            if row.started != nil, !row.path.isEmpty, !row.identifier.isEmpty, !row.executable.isEmpty {
                identified.append(row)
                continue
            }
            guard exiting.contains(where: { owner in
                row.pid == owner.pid && (row.started == nil || row.started == owner.started)
                    && (row.path.isEmpty || row.path == owner.path)
                    && (row.identifier.isEmpty || row.identifier == owner.identifier)
                    && (row.executable.isEmpty || row.executable == owner.executable)
            }) else { return .unreadable }
            pending = true
        }
        guard approval.permits(AppSessions.classify(identified,item:item),processes:live) else {
            return .changed
        }
        return pending ? .exiting : .confirmed
    }

    /// Yield to the main run loop and resample both sources within the original quit deadline.
    @MainActor static func confirm(until deadline: ContinuousClock.Instant,
                                   observe: () async -> Self) async -> Self {
        let end = min(deadline, ContinuousClock.now.advanced(by:.milliseconds(500)))
        while !Task.isCancelled {
            let result = await observe()
            guard !Task.isCancelled else { return .cancelled }
            guard result == .exiting else { return result }
            let now = ContinuousClock.now
            guard now < end else { return .unreadable }
            do { try await Task.sleep(until:min(end,now.advanced(by:.milliseconds(50))),clock:.continuous) }
            catch { return .cancelled }
            guard ContinuousClock.now < end else { return .unreadable }
        }
        return .cancelled
    }
}
