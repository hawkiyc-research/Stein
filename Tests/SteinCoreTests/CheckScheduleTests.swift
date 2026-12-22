import SteinLocalization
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
            XCTAssertEqual(checks.next(deadlines: reminder, now: early, in: taipei), ten)
            checks.completed(at: early, failed: false, in: taipei)
            XCTAssertEqual(checks.next(deadlines: reminder, now: early, in: taipei), ten)
            XCTAssertTrue(checks.isDue(at: ten, in: taipei))
            let late = ten.addingTimeInterval(60)
            XCTAssertEqual(checks.next(deadlines: reminder, now: late, in: taipei), late)
            checks.completed(at: late, failed: false, in: taipei)
            XCTAssertEqual(checks.next(deadlines: reminder, now: late, in: taipei), later)
            XCTAssertFalse(checks.isDue(at: late, in: taipei))
        }
    }

    func testSwitchFrequencyAndTimeZoneWithPendingRetry() {
        let start = date("2026-06-09T08:00:00+08:00")
        var schedule = CheckSchedule(now: start, in: taipei)
        XCTAssertEqual(schedule.frequency, .daily)
        XCTAssertEqual(schedule.next(deadlines: [:], now: start, in: taipei), date("2026-06-09T10:00:00+08:00"))
        schedule.reschedule(.weekly, at: start, in: taipei)
        XCTAssertEqual(schedule.next(deadlines: [:], now: start, in: taipei), date("2026-06-15T10:00:00+08:00"))
        schedule.completed(at: start, failed: true, in: taipei)
        let retry = start.addingTimeInterval(900)
        schedule.reschedule(.monthly, at: start, in: taipei)
        XCTAssertEqual(schedule.next(deadlines: ["a": start], now: start, in: taipei), retry)
        schedule.completed(at: retry, failed: true, in: taipei)
        XCTAssertEqual(schedule.next(deadlines: ["a": start], now: retry, in: taipei), date("2026-07-01T10:00:00+08:00"))
        let paris = TimeZone(identifier: "Europe/Paris")!
        XCTAssertEqual(schedule.next(deadlines: [:], now: retry, in: paris), date("2026-07-01T10:00:00+02:00"))
    }

    func testCalendarCheckCanPrecedeRetry() {
        let now = date("2026-06-01T09:59:00+08:00")
        var schedule = CheckSchedule(frequency: .weekly, now: now, in: taipei)
        schedule.completed(at: now, failed: true, in: taipei)
        XCTAssertEqual(schedule.next(deadlines: [:], now: now, in: taipei), now.addingTimeInterval(60))
    }

    func testDailyWeekendCatchUpCoversMondayMorningEvenAcrossDST() {
        let ny = TimeZone(identifier: "America/New_York")!
        var schedule = CheckSchedule(now: date("2026-03-06T18:00:00-05:00"), in: ny)
        let monday = date("2026-03-09T09:00:00-04:00")
        let tuesday = date("2026-03-10T10:00:00-04:00")
        XCTAssertEqual(schedule.next(deadlines: [:], now: monday, in: ny), monday)
        schedule.completed(at: monday, failed: false, in: ny)
        for hour in [1, 4, 8, 13] {
            XCTAssertEqual(schedule.next(deadlines: [:], now: monday.addingTimeInterval(Double(hour)*3600), in: ny), tuesday)
        }
    }

    func testFirstOfMonthCatchUpCollapsesMonthsAndDoesNotRepeatAtTen() {
        var checks = CheckSchedule(frequency: .monthly, now: date("2026-12-18T18:00:00+08:00"), in: taipei)
        let wake = date("2027-03-01T06:30:00+08:00")
        XCTAssertTrue(checks.isDue(at: wake, in: taipei))
        checks.completed(at: wake, failed: false, in: taipei)
        let expected = date("2027-04-01T10:00:00+08:00")
        XCTAssertEqual(checks.next(deadlines: [:], now: wake, in: taipei), expected)
        XCTAssertEqual(checks.next(deadlines: [:], now: date("2027-03-27T18:00:00+08:00"), in: taipei), expected)
    }

    func testReminderBeforeTenDoesNotCountAsCatchUp() {
        let wake = date("2026-12-21T07:50:00+08:00")
        let due = date("2026-12-21T08:00:00+08:00")
        let ten = date("2026-12-21T10:00:00+08:00")
        var checks = CheckSchedule(frequency: .weekly, now: wake, in: taipei)
        let reminder = ["demo": due]
        XCTAssertEqual(checks.next(deadlines: reminder, now: wake, in: taipei), due)
        XCTAssertEqual(checks.next(deadlines: reminder, now: due, in: taipei), due)
        checks.completed(at: due, failed: false, in: taipei)
        XCTAssertEqual(checks.next(deadlines: [:], now: due, in: taipei), ten)
        checks.completed(at: ten, failed: false, in: taipei)
        let later = ten.addingTimeInterval(3600)
        XCTAssertEqual(checks.next(deadlines: ["demo": later], now: ten, in: taipei), later)
    }

    func testPauseDoesNotAccumulateMissedChecksAndChangingFrequencyCannotRepeatACatchUp() {
        let start = date("2026-12-20T10:00:00+08:00")
        var checks = CheckSchedule(frequency: .weekly, now: start, in: taipei)
        let morning = date("2026-12-28T06:30:00+08:00")
        checks.completed(at: morning, failed: false, in: taipei)
        checks.reschedule(.daily, at: morning, in: taipei)
        XCTAssertEqual(checks.next(deadlines: [:], now: morning, in: taipei), date("2026-12-29T10:00:00+08:00"))
        checks.reschedule(.weekly, at: morning, in: taipei)
        XCTAssertEqual(checks.next(deadlines: [:], now: morning, in: taipei), date("2027-01-04T10:00:00+08:00"))
        checks.completed(at: morning, failed: true, in: taipei)
        let resume = date("2027-01-21T14:00:00+08:00")
        checks.restartMonitoring(at: resume, in: taipei)
        XCTAssertEqual(checks.next(deadlines: [:], now: resume, in: taipei), date("2027-01-25T10:00:00+08:00"))
    }

    func testLanguageOverridesAndSystemFallback() {
        let samples: [(Language, [String])] = [
            (.traditionalChinese, ["zh-Hant-TW", "zh-Hans", "zh_CN", "ZH"]),
            (.spanish, ["es", "es-419", "es_MX"]), (.german, ["de-DE", "DE_at"]),
            (.french, ["fr-FR", "fr_CA"]), (.japanese, ["ja", "ja-JP"]),
            (.korean, ["ko", "ko-KR", "ko_KR", "KO", "ko-Kore-KR"]),
            (.english, ["en-GB", "zhx", "frx", "it-IT", "kor", "kox-KR", ""])
        ]
        let explicit = Language.allCases.filter { $0 != .system }
        XCTAssertEqual(Set(samples.map(\.0)), Set(explicit))
        for (expected, locales) in samples {
            for locale in locales {
                XCTAssertEqual(Language.system.resolved(preferred: locale), expected, locale)
                for choice in explicit {
                    XCTAssertEqual(choice.resolved(preferred: locale), choice)
                }
            }
        }
    }

    func testKoreanPermissionAndHandoffMessages() {
        let language = Language.korean
        XCTAssertEqual(language.title, "한국어")
        XCTAssertEqual(language.text(.followSystem), "시스템 설정 따르기")
        XCTAssertEqual(language.text(.appManagement), "앱 관리")
        XCTAssertEqual(language.text(.backgroundActivity), "백그라운드 실행")
        XCTAssertEqual(language.text(.selectionFraction(2, 9)), "9개 중 2개 선택")
        XCTAssertEqual(language.text(.monitorCount(1)), "항목 1개 모니터링 중")
        XCTAssertTrue(language.text(.manualReopen(3)).contains("3개"))
        let help = language.text(.updaterHelp("SteinUpdater", "Stein"))
        XCTAssertTrue(help.contains("Stein 종료 후 SteinUpdater"))
    }

    func testLanguageSwitchRefreshesLabelsAndInterpolations() {
        let original = Language.current
        defer { original.apply() }
        let samples: [(Language, String, String, String)] = [
            (.english, "Check for Updates", "Updated", "Updating Stein"),
            (.traditionalChinese, "檢查更新", "更新完成", "正在更新 Stein"),
            (.spanish, "Buscar actualizaciones", "Actualizado", "Actualizando Stein"),
            (.german, "Nach Updates suchen", "Aktualisiert", "Stein wird aktualisiert"),
            (.french, "Rechercher des mises à jour", "À jour", "Mise à jour de Stein"),
            (.japanese, "アップデートを確認", "完了", "Stein をアップデート中"),
            (.korean, "업데이트 확인", "업데이트 완료", "Stein 업데이트 중")
        ]
        XCTAssertEqual(samples.map(\.0), Language.allCases.filter { $0 != .system })
        for (language, check, updated, updater) in samples {
            language.apply()
            XCTAssertEqual(tr(.checkUpdates), check)
            XCTAssertEqual(UpdateStatus.verified.title, updated)
            XCTAssertEqual(tr(.updatingStein), updater)
            XCTAssertTrue(tr(.monitorCount(123)).contains("123"))
            let question = tr(.dependencyQuestion("App A", "Lib B"))
            XCTAssertTrue(question.contains("App A") && question.contains("Lib B"))
            XCTAssertTrue(tr(.exitTimeout("90")).contains("90"))
        }
    }
}
