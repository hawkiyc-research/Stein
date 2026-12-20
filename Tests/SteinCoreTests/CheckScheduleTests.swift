import XCTest
import SteinCore

final class CheckScheduleTests: XCTestCase {
    private let taipei = TimeZone(identifier: "Asia/Taipei")!

    private func date(_ iso: String) -> Date {
        ISO8601DateFormatter().date(from: iso)!
    }

    func testAllFrequenciesBeforeAndAtTenOnMondayTheFirst() {
        let ten = date("2026-06-01T10:00:00+08:00")
        let before = ten.addingTimeInterval(-0.5)
        for frequency in CheckFrequency.allCases {
            XCTAssertEqual(frequency.nextDate(after: before, in: taipei), ten)
        }
        XCTAssertEqual(CheckFrequency.daily.nextDate(after: ten, in: taipei), date("2026-06-02T10:00:00+08:00"))
        XCTAssertEqual(CheckFrequency.weekly.nextDate(after: ten, in: taipei), date("2026-06-08T10:00:00+08:00"))
        XCTAssertEqual(CheckFrequency.monthly.nextDate(after: ten, in: taipei), date("2026-07-01T10:00:00+08:00"))
    }

    func testCalendarBoundariesAndDaylightSaving() {
        let ny = TimeZone(identifier: "America/New_York")!
        XCTAssertEqual(CheckFrequency.daily.nextDate(after: date("2026-03-07T10:05:00-05:00"), in: ny),
                       date("2026-03-08T10:00:00-04:00"))
        XCTAssertEqual(CheckFrequency.weekly.nextDate(after: date("2026-10-30T19:00:00-04:00"), in: ny),
                       date("2026-11-02T10:00:00-05:00"))
        XCTAssertEqual(CheckFrequency.monthly.nextDate(after: date("2028-02-29T12:00:00+08:00"), in: taipei),
                       date("2028-03-01T10:00:00+08:00"))
        XCTAssertEqual(CheckFrequency.monthly.nextDate(after: date("2026-12-31T22:00:00+08:00"), in: taipei),
                       date("2027-01-01T10:00:00+08:00"))
    }

    func testWakeAndManualChecksNeverShiftTheCalendarOrAdvanceADeferredReminder() {
        let early = date("2026-06-01T09:50:00+08:00")
        let ten = date("2026-06-01T10:00:00+08:00")
        let later = date("2026-06-01T11:00:00+08:00")
        let reminder = ["a": later]
        for frequency in CheckFrequency.allCases {
            var checks = CheckSchedule(frequency: frequency, now: early, in: taipei)
            XCTAssertEqual(checks.next(deadlines: reminder, wake: true, now: early), early)
            checks.completed(at: early, failed: false, in: taipei)
            XCTAssertEqual(checks.next(deadlines: reminder, wake: false, now: early), ten)
            XCTAssertTrue(checks.isDue(at: ten))
            let late = ten.addingTimeInterval(60)
            XCTAssertEqual(checks.next(deadlines: reminder, wake: false, now: late), late)
            checks.completed(at: late, failed: false, in: taipei)
            XCTAssertEqual(checks.next(deadlines: reminder, wake: false, now: late), later)
            XCTAssertFalse(checks.isDue(at: late))
        }
    }

    func testSwitchFrequencyAndTimeZoneWithPendingRetry() {
        let start = date("2026-06-09T08:00:00+08:00")
        var schedule = CheckSchedule(now: start, in: taipei)
        XCTAssertEqual(schedule.frequency, .daily)
        XCTAssertEqual(schedule.next(deadlines: [:], wake: false, now: start), date("2026-06-09T10:00:00+08:00"))
        schedule.reschedule(.weekly, at: start, in: taipei)
        XCTAssertEqual(schedule.next(deadlines: [:], wake: false, now: start), date("2026-06-15T10:00:00+08:00"))
        schedule.completed(at: start, failed: true, in: taipei)
        let retry = start.addingTimeInterval(900)
        schedule.reschedule(.monthly, at: start, in: taipei)
        XCTAssertEqual(schedule.next(deadlines: ["a": start], wake: false, now: start), retry)
        schedule.completed(at: retry, failed: true, in: taipei)
        XCTAssertEqual(schedule.next(deadlines: ["a": start], wake: false, now: retry), date("2026-07-01T10:00:00+08:00"))
        schedule.reschedule(.monthly, at: retry, in: TimeZone(identifier: "Europe/Paris")!)
        XCTAssertEqual(schedule.next(deadlines: [:], wake: false, now: retry), date("2026-07-01T10:00:00+02:00"))
    }

    func testCalendarCheckCanPrecedeRetry() {
        let now = date("2026-06-01T09:59:00+08:00")
        var schedule = CheckSchedule(frequency: .weekly, now: now, in: taipei)
        schedule.completed(at: now, failed: true, in: taipei)
        XCTAssertEqual(schedule.next(deadlines: [:], wake: false, now: now), now.addingTimeInterval(60))
    }

    func testLanguageOverridesAndSystemFallback() {
        for locale in ["zh-Hant-TW", "zh-Hans", "zh_CN", "ZH"] {
            XCTAssertTrue(Language.system.usesChinese(preferred: locale))
            XCTAssertFalse(Language.english.usesChinese(preferred: locale))
        }
        for locale in ["en-GB", "fr-FR", "ja", "zhx", ""] {
            XCTAssertFalse(Language.system.usesChinese(preferred: locale))
            XCTAssertTrue(Language.traditionalChinese.usesChinese(preferred: locale))
        }
    }
}
