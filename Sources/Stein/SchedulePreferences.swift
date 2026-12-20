import Foundation
import SteinCore

// The menu setting predates the persisted calendar. Never infer missed checks
// for time before a schedule was recorded or for a different frequency.
struct SchedulePreferences {
    let defaults: UserDefaults
    private let frequencyKey = "checkFrequency"
    private let scheduleKey = "checkSchedule.v1"

    func load(now: Date = Date(), in timeZone: TimeZone = .autoupdatingCurrent) -> CheckSchedule {
        let stored = defaults.string(forKey: frequencyKey) ?? ""
        let frequency = CheckFrequency(rawValue: stored) ?? .daily
        if let data = defaults.data(forKey: scheduleKey),
           let saved = try? PropertyListDecoder().decode(CheckSchedule.self, from: data),
           saved.frequency == frequency {
            return saved
        }
        return CheckSchedule(frequency: frequency, now: now, in: timeZone)
    }

    func save(_ schedule: CheckSchedule) throws {
        let data = try PropertyListEncoder().encode(schedule)
        defaults.set(schedule.frequency.rawValue, forKey: frequencyKey)
        defaults.set(data, forKey: scheduleKey)
    }
}
