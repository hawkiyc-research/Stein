import SteinLocalization
import Foundation

public enum CheckFrequency: String, CaseIterable, Codable, Sendable {
    case daily, weekly, monthly

    public var title: String {
        switch self {
        case .daily: return tr(.daily)
        case .weekly: return tr(.weekly)
        case .monthly: return tr(.monthly)
        }
    }

    fileprivate static func calendar(in timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        calendar.firstWeekday = 2 // Monday in every locale.
        return calendar
    }

    fileprivate var period: Calendar.Component {
        switch self {
        case .daily: return .day
        case .weekly: return .weekOfYear
        case .monthly: return .month
        }
    }

    public func nextDate(after now: Date, in timeZone: TimeZone = .autoupdatingCurrent) -> Date {
        let calendar = Self.calendar(in: timeZone)
        var match = DateComponents(hour: 10, minute: 0, second: 0)
        switch self {
        case .daily: break
        case .weekly: match.weekday = calendar.firstWeekday
        case .monthly: match.day = 1
        }
        return calendar.nextDate(after: now, matching: match, matchingPolicy: .nextTime,
                                 repeatedTimePolicy: .first) ?? .distantFuture
    }
}

public struct CheckSchedule: Codable, Sendable {
    public private(set) var frequency: CheckFrequency
    // Store civil dates without a time zone. A scheduled Monday remains Monday at
    // 10 local time after travel. Reminders and the short retry are absolute dates.
    private var regular: DateComponents
    private var lastRoutineDay: DateComponents?
    private var lastFailure: Date?
    private var retryAt: Date?

    public init(frequency: CheckFrequency = .daily, now: Date = Date(), in timeZone: TimeZone = .autoupdatingCurrent) {
        self.frequency = frequency
        regular = Self.slot(frequency, after: now, lastRoutine: nil, in: timeZone)
    }

    private static func slot(_ frequency: CheckFrequency, after now: Date, lastRoutine: DateComponents?,
                             in timeZone: TimeZone) -> DateComponents {
        let calendar = CheckFrequency.calendar(in: timeZone)
        // An early catch-up consumes the entire current day, Monday-based week
        // or month, including any 10:00 slot still ahead in that period.
        var anchor = now
        if let lastRoutine, let day = calendar.date(from: lastRoutine),
           let period = calendar.dateInterval(of: frequency.period, for: day) {
            anchor = max(now, period.end)
        }
        let next = frequency.nextDate(after: anchor, in: timeZone)
        return calendar.dateComponents([.year, .month, .day, .hour], from: next)
    }

    private func regularDate(in timeZone: TimeZone) -> Date {
        CheckFrequency.calendar(in: timeZone).date(from: regular) ?? .distantPast
    }

    public func isDue(at now: Date = Date(), in timeZone: TimeZone = .autoupdatingCurrent) -> Bool {
        regularDate(in: timeZone) <= now
    }

    public mutating func reschedule(_ frequency: CheckFrequency, at now: Date = Date(),
                                    in timeZone: TimeZone = .autoupdatingCurrent) {
        self.frequency = frequency
        regular = Self.slot(frequency, after: now, lastRoutine: lastRoutineDay, in: timeZone)
    }

    public mutating func restartMonitoring(at now: Date = Date(), in timeZone: TimeZone = .autoupdatingCurrent) {
        // Time spent with an empty list creates no backlog or pending retries.
        lastFailure = nil
        retryAt = nil
        reschedule(frequency, at: now, in: timeZone)
    }

    public mutating func completed(at now: Date = Date(), failed: Bool, in timeZone: TimeZone = .autoupdatingCurrent) {
        // A manual check, reminder or retry before the regular slot leaves it intact.
        // If several events are due, the same inventory scan satisfies them together.
        if isDue(at: now, in: timeZone) {
            lastRoutineDay = CheckFrequency.calendar(in: timeZone).dateComponents([.year, .month, .day], from: now)
            reschedule(frequency, at: now, in: timeZone)
        }
        retryAt = failed && retryAt == nil ? now.addingTimeInterval(Policy.retryDelay) : nil
        lastFailure = failed ? now : nil
    }

    public func next(deadlines: [String: Date], now: Date = Date(), in timeZone: TimeZone = .autoupdatingCurrent) -> Date {
        // An expired reminder that just failed must not cause an immediate retry loop.
        let reminder = deadlines.values.lazy.filter { $0 > (lastFailure ?? .distantPast) }.min()
        return max(now, min(regularDate(in: timeZone), retryAt ?? .distantFuture, reminder ?? .distantFuture))
    }
}
