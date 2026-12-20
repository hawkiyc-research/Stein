import AppKit
import ServiceManagement
import SteinCore
import SwiftUI
import XCTest
@testable import Stein

final class ApplicationMenuTests: XCTestCase {
    @MainActor private func menu(_ title: String) throws -> NSMenu {
        let root = try XCTUnwrap(NSApp.mainMenu?.items.first?.submenu)
        return try XCTUnwrap(root.item(withTitle: title)?.submenu)
    }

    @MainActor private func pick(_ value: String, in menu: NSMenu) throws {
        let item = try XCTUnwrap(menu.items.first { $0.representedObject as? String == value })
        let action = try XCTUnwrap(item.action)
        XCTAssertTrue(NSApp.sendAction(action, to: item.target, from: item))
    }

    @MainActor private func selected(_ menu: NSMenu) -> [String] {
        menu.items.filter { $0.state == .on }.compactMap { $0.representedObject as? String }
    }

    @MainActor func testSwitchMenusWithoutChangingWindowSelectionOrStoredReminders() async throws {
        guard ProcessInfo.processInfo.environment["STEIN_TEST_APP_SESSIONS"] == "1" else {
            throw XCTSkip("Run menu integration tests in a logged-in macOS session")
        }
        let suite = "SteinTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let savedMenu = NSApplication.shared.mainMenu
        let savedLanguage: Language = Language.isChinese ? .traditionalChinese : .english
        let monitor = PermissionMonitor(login: .init(hasPayload: { true }, status: { .enabled }, register: { XCTFail() }),
                                        probe: { .allowed }, request: { XCTFail(); return false })
        let file = PreferenceFile(url: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let controller = Controller(permissions: monitor, store: file, defaults: defaults)
        defer {
            controller.preferences = Preferences()
            controller.hide()
            NSApp.mainMenu = savedMenu
            savedLanguage.apply()
            defaults.removePersistentDomain(forName: suite)
        }

        controller.configureMenu()
        let systemChinese = Language.system.usesChinese(preferred: Locale.preferredLanguages.first ?? "en")
        XCTAssertEqual(controller.usesChinese, systemChinese)
        XCTAssertEqual(try selected(menu(systemChinese ? "檢查更新頻率" : "Update Check Frequency")), ["daily"])
        let firstLanguages = try menu(systemChinese ? "語言" : "Language")
        XCTAssertEqual(selected(firstLanguages), ["system"])

        let item = Item(token: "demo", version: "1")
        controller.installed = [item]
        controller.checked = [item.id]
        controller.preferences.confirm([item], selection: controller.checked)
        controller.preferences.deferUpdates([item.id], until: .day, candidates: [Update(item, "2")])
        let original = controller.preferences
        controller.present(.picker)
        let window = try XCTUnwrap(controller.main)
        try pick("english", in: firstLanguages)
        let english = try menu("Update Check Frequency")
        XCTAssertEqual(english.items.map(\.title), ["Daily", "Weekly", "Monthly"])
        XCTAssertEqual(try selected(menu("Language")), ["english"])
        XCTAssertEqual(Reminder.day.title, "Remind me in 24 hours")
        try pick("weekly", in: english)
        XCTAssertEqual(controller.checks.frequency, .weekly)
        XCTAssertEqual(selected(english), ["weekly"])

        let response = Task { @MainActor in
            await controller.ask {
                PromptText(title: tr("標題", "Title"), message: "Test", detail: "", negative: "Cancel", positive: "OK")
            }
        }
        defer { for prompt in controller.prompts.reversed() { prompt.resolve(false) } }
        for _ in 0..<40 where controller.prompts.isEmpty { try await Task.sleep(for: .milliseconds(10)) }
        let prompt = try XCTUnwrap(controller.prompts.first)
        let host = try XCTUnwrap(prompt.window.contentView as? NSHostingView<PromptView>)
        XCTAssertEqual(host.rootView.title, "Title")
        try pick("traditionalChinese", in: menu("Language"))
        XCTAssertTrue(controller.prompts.first === prompt)
        XCTAssertEqual(host.rootView.title, "標題")
        prompt.resolve(true)
        let approved = await response.value
        XCTAssertTrue(approved)
        let chinese = try menu("檢查更新頻率")
        XCTAssertEqual(chinese.items.map(\.title), ["每天", "每週", "每月"])
        XCTAssertEqual(selected(chinese), ["weekly"])
        XCTAssertEqual(try selected(menu("語言")), ["traditionalChinese"])
        XCTAssertEqual(Reminder.day.title, "24 小時後提醒我")
        XCTAssertTrue(controller.usesChinese)
        try pick("monthly", in: chinese)
        XCTAssertEqual(selected(chinese), ["monthly"])
        XCTAssertTrue(controller.main === window)
        XCTAssertEqual(controller.screen, .picker)
        XCTAssertEqual(controller.checked, [item.id])
        XCTAssertEqual(controller.preferences, original)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.url.path))

        let reopened = Controller(permissions: monitor, store: file, defaults: try XCTUnwrap(UserDefaults(suiteName: suite)))
        reopened.configureMenu()
        XCTAssertEqual(try selected(menu("檢查更新頻率")), ["monthly"])
        XCTAssertEqual(try selected(menu("語言")), ["traditionalChinese"])
        try pick("system", in: menu("語言"))
        XCTAssertEqual(reopened.usesChinese, systemChinese)
        XCTAssertEqual(try selected(menu(systemChinese ? "語言" : "Language")), ["system"])
        let frequency = try menu(systemChinese ? "檢查更新頻率" : "Update Check Frequency")
        try pick("daily", in: frequency)
        XCTAssertEqual(selected(frequency), ["daily"])
        XCTAssertEqual(reopened.checks.frequency, .daily)
    }
}
