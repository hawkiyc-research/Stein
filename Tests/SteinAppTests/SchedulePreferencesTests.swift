import XCTest
import SteinCore
@testable import Stein

final class SchedulePreferencesTests: XCTestCase {
    private let taipei = TimeZone(identifier: "Asia/Taipei")!

    private func date(_ local: String) -> Date {
        ISO8601DateFormatter().date(from: local + ":00+08:00")!
    }

    private func storage() throws -> SchedulePreferences {
        let name = "Stein.Calendar.Tests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        addTeardownBlock { defaults.removePersistentDomain(forName: name) }
        return SchedulePreferences(defaults: defaults)
    }

    private func weeklyPlanBeforeShutdown() throws -> SchedulePreferences {
        let store = try storage()
        let friday = date("2026-12-18T18:00")
        let checks = CheckSchedule(frequency: .weekly, now: friday, in: taipei)
        XCTAssertEqual(checks.next(deadlines: [:], now: friday, in: taipei), date("2026-12-21T10:00"))
        try store.save(checks)
        return store
    }

    // Each event loads a fresh schedule, just as a new Stein process does at login.
    private func runIfDue(_ store: SchedulePreferences, _ local: String) throws -> Bool {
        let now = date(local)
        var checks = store.load(now: now, in: taipei)
        guard checks.next(deadlines: [:], now: now, in: taipei) <= now else { return false }
        checks.completed(at: now, failed: false, in: taipei)
        try store.save(checks)
        return true
    }

    func testMissedMondayChecksTuesdayAndWaitsUntilTenNextMonday() throws {
        let store = try weeklyPlanBeforeShutdown()
        XCTAssertTrue(try runIfDue(store, "2026-12-22T09:00"))
        XCTAssertFalse(try runIfDue(store, "2026-12-22T13:00"))
        XCTAssertFalse(try runIfDue(store, "2026-12-23T09:00"))
        XCTAssertFalse(try runIfDue(store, "2026-12-28T06:30"))
        XCTAssertTrue(try runIfDue(store, "2026-12-28T10:00"))
        XCTAssertFalse(try runIfDue(store, "2026-12-28T10:01"))
    }

    func testWeekOfflineChecksNextMondayAt0630AndSkipsTen() throws {
        let store = try weeklyPlanBeforeShutdown()
        XCTAssertTrue(try runIfDue(store, "2026-12-28T06:30"))
        XCTAssertFalse(try runIfDue(store, "2026-12-28T06:31"))
        XCTAssertFalse(try runIfDue(store, "2026-12-28T10:00"))
        XCTAssertFalse(try runIfDue(store, "2027-01-03T23:59"))
        XCTAssertFalse(try runIfDue(store, "2027-01-04T09:59"))
        XCTAssertTrue(try runIfDue(store, "2027-01-04T10:00"))
    }

    func testFailedCatchUpGetsOneRetryAcrossRestartsAndKeepsTheNextMonday() throws {
        let store = try weeklyPlanBeforeShutdown()
        let morning = date("2026-12-28T06:30")
        let retry = date("2026-12-28T06:45")
        var checks = store.load(now: morning, in: taipei)
        checks.completed(at: morning, failed: true, in: taipei)
        try store.save(checks)
        let earlierReminder = ["a": morning]
        checks = store.load(now: morning, in: taipei)
        XCTAssertEqual(checks.next(deadlines: earlierReminder, now: morning, in: taipei), retry)
        checks.completed(at: retry, failed: true, in: taipei)
        try store.save(checks)
        checks = store.load(now: retry, in: taipei)
        XCTAssertEqual(checks.next(deadlines: earlierReminder, now: retry, in: taipei), date("2027-01-04T10:00"))
    }

    @MainActor private func session(_ plan: CheckSchedule, enabled: Bool, snoozeAt: Date? = nil) throws -> Controller {
        let isolated = try storage()
        try isolated.save(plan)
        let file = PreferenceFile(url: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let item = Item(token: "demo", version: "1")
        var settings = Preferences()
        settings.confirm([item], selection: enabled ? [item.id] : [])
        if let snoozeAt {
            settings.deferUpdates([item.id], until: .hour, candidates: [Update(item, "2")], now: snoozeAt)
        }
        try file.save(settings)
        let controller = Controller(store: file, defaults: isolated.defaults)
        controller.startSession(background: true)
        return controller
    }

    @MainActor func testBackgroundLoginAndRepeatedWakeOnlyArmTheFutureSlot() async throws {
        // Keep the slot well in the future even if the test starts close to 10 AM.
        let now = Date()
        let plan = CheckSchedule(frequency: .weekly, now: now.addingTimeInterval(3600))
        let expected = plan.next(deadlines: [:], now: now)
        let controller = try session(plan, enabled: true)
        defer { controller.sleep() }
        XCTAssertEqual(controller.nextBackgroundCheck, expected)
        for _ in 0..<3 {
            controller.sleep()
            XCTAssertNil(controller.nextBackgroundCheck)
            controller.wake()
            XCTAssertEqual(controller.nextBackgroundCheck, expected)
        }
        XCTAssertEqual(controller.screen, .idle)
    }

    @MainActor func testPersistedReminderWinsTheSharedTimerWithoutMovingWeeklyCheck() async throws {
        let now = Date(timeIntervalSince1970: Date().timeIntervalSince1970.rounded(.down))
        let due = now.addingTimeInterval(3600)
        let plan = CheckSchedule(frequency: .weekly, now: now.addingTimeInterval(7200))
        let regular = plan.next(deadlines: [:], now: now)
        let controller = try session(plan, enabled: true, snoozeAt: now)
        defer { controller.sleep() }
        XCTAssertEqual(controller.preferences.nextDeadline, due)
        XCTAssertEqual(controller.nextBackgroundCheck, due)
        controller.sleep()
        controller.wake()
        XCTAssertEqual(controller.nextBackgroundCheck, due)
        XCTAssertEqual(controller.checks.next(deadlines: [:], now: now), regular)
    }

    @MainActor func testSleepingCheckResumesOnceWithoutMovingTheTimer() async throws {
        let plan = CheckSchedule(now: Date().addingTimeInterval(3600))
        let controller = try session(plan, enabled: true)
        defer { controller.sleep() }
        let original = try XCTUnwrap(controller.nextBackgroundCheck)
        controller.sleep()
        let started = expectation(description: "Result received during sleep")
        let handled = expectation(description: "Result handled after wake")
        var count = 0
        Task { @MainActor in
            started.fulfill()
            await controller.waitUntilAwake()
            count += 1
            handled.fulfill()
        }
        await fulfillment(of: [started], timeout: 2)
        XCTAssertEqual(count, 0)
        controller.wake()
        controller.wake()
        await fulfillment(of: [handled], timeout: 2)
        XCTAssertEqual(count, 1)
        XCTAssertEqual(controller.nextBackgroundCheck, original)
    }

    @MainActor func testOverdueLoginArmsCatchUpAndPausedMonitoringStaysIdle() async throws {
        let plan = CheckSchedule(now: Date().addingTimeInterval(-3 * 86400))
        let due = try session(plan, enabled: true)
        defer { due.sleep() }
        let fire = try XCTUnwrap(due.nextBackgroundCheck)
        XCTAssertLessThanOrEqual(fire.timeIntervalSinceNow, 1.1)
        due.sleep()
        due.wake()
        XCTAssertLessThanOrEqual(try XCTUnwrap(due.nextBackgroundCheck).timeIntervalSinceNow, 1.1)
        due.sleep()

        let paused = try session(plan, enabled: false)
        defer { paused.sleep() }
        XCTAssertNil(paused.nextBackgroundCheck)
        paused.sleep()
        paused.wake()
        XCTAssertNil(paused.nextBackgroundCheck)
    }

    func testFirstLaunchWithOnlyOldMenuSettingsStartsWithNextSlot() throws {
        let store = try storage()
        store.defaults.set("weekly", forKey: "checkFrequency")
        let now = date("2026-12-23T12:00")
        let checks = store.load(now: now, in: taipei)
        XCTAssertEqual(checks.frequency, .weekly)
        XCTAssertEqual(checks.next(deadlines: [:], now: now, in: taipei), date("2026-12-28T10:00"))
        try store.save(checks)
        store.defaults.set("monthly", forKey: "checkFrequency")
        let changed = store.load(now: now, in: taipei)
        XCTAssertEqual(changed.next(deadlines: [:], now: now, in: taipei), date("2027-01-01T10:00"))
    }
}
