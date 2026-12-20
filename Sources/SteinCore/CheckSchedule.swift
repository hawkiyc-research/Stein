import Foundation

public enum CheckFrequency: String, CaseIterable, Sendable {
    case daily, weekly, monthly

    public var title: String {
        switch self {
        case .daily: return tr("每天", "Daily")
        case .weekly: return tr("每週", "Weekly")
        case .monthly: return tr("每月", "Monthly")
        }
    }

    public func nextDate(after now: Date, in timeZone: TimeZone = .autoupdatingCurrent) -> Date {
        // Anchor to the local civil clock, including across DST and changes of month.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        var match = DateComponents(hour: 10, minute: 0, second: 0)
        switch self {
        case .daily: break
        case .weekly: match.weekday = 2 // Monday, regardless of the locale's first weekday.
        case .monthly: match.day = 1
        }
        return calendar.nextDate(after: now, matching: match, matchingPolicy: .nextTime,
                                 repeatedTimePolicy: .first) ?? .distantFuture
    }
}

public struct CheckSchedule: Sendable {
    public private(set) var frequency: CheckFrequency
    private var regular: Date
    private var lastFailure: Date?
    private var retryAt: Date?

    public init(frequency: CheckFrequency = .daily, now: Date = Date(), in timeZone: TimeZone = .autoupdatingCurrent) {
        self.frequency = frequency
        regular = frequency.nextDate(after: now, in: timeZone)
    }

    public func isDue(at now: Date = Date()) -> Bool { regular <= now }

    // Rebase only the calendar event. Reminders and the one early retry are independent.
    public mutating func reschedule(_ frequency: CheckFrequency, at now: Date = Date(),
                                    in timeZone: TimeZone = .autoupdatingCurrent) {
        self.frequency = frequency
        regular = frequency.nextDate(after: now, in: timeZone)
    }

    public mutating func completed(at now: Date = Date(), failed: Bool, in timeZone: TimeZone = .autoupdatingCurrent) {
        regular = frequency.nextDate(after: now, in: timeZone)
        retryAt = failed && retryAt == nil ? now.addingTimeInterval(Policy.retryDelay) : nil
        lastFailure = failed ? now : nil
    }

    public func next(deadlines: [String: Date], wake: Bool, now: Date = Date()) -> Date {
        if wake { return now }
        // An expired reminder that just failed must not cause an immediate retry loop.
        let reminder = deadlines.values.lazy.filter { $0 > (lastFailure ?? .distantPast) }.min()
        return max(now, min(regular, retryAt ?? .distantFuture, reminder ?? .distantFuture))
    }
}
