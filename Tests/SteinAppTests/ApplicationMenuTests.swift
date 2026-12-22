import SteinLocalization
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
        try prepareWindowTestHost()
        let suite = "SteinTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let savedMenu = NSApp.mainMenu
        let savedLanguage = Language.current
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
        let systemLanguage = Language.system.resolved()
        XCTAssertEqual(controller.interfaceLanguage, systemLanguage)
        XCTAssertEqual(try selected(menu(systemLanguage.text(.frequency))), ["daily"])
        let firstLanguages = try menu(systemLanguage.text(.language))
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
                PromptText(title: tr(.language), message: "Test", detail: "", negative: "Cancel", positive: "OK")
            }
        }
        defer { for prompt in controller.prompts.reversed() { prompt.resolve(false) } }
        for _ in 0..<40 where controller.prompts.isEmpty { try await Task.sleep(for: .milliseconds(10)) }
        let prompt = try XCTUnwrap(controller.prompts.first)
        let host = try XCTUnwrap(prompt.window.contentView as? NSHostingView<PromptView>)
        XCTAssertEqual(host.rootView.title, "Language")
        let choices: [(Language, String, String)] = [
            (.spanish, "Idioma", "Cada semana"), (.german, "Sprache", "Wöchentlich"),
            (.french, "Langue", "Chaque semaine"), (.japanese, "言語", "毎週"),
            (.korean, "언어", "매주")
        ]
        for (language, title, weekly) in choices {
            try pick(language.rawValue, in: menu(tr(.language)))
            XCTAssertEqual(controller.interfaceLanguage, language)
            XCTAssertEqual(try selected(menu(title)), [language.rawValue])
            XCTAssertEqual(try menu(tr(.frequency)).items[1].title, weekly)
            XCTAssertEqual(try selected(menu(tr(.frequency))), ["weekly"])
            XCTAssertTrue(controller.prompts.first === prompt)
            XCTAssertEqual(host.rootView.title, title)
            XCTAssertTrue(controller.main === window)
            XCTAssertEqual(controller.checked, [item.id])
            XCTAssertEqual(controller.preferences, original)
            XCTAssertEqual(defaults.string(forKey: "interfaceLanguage"), language.rawValue)
        }
        XCTAssertEqual(try menu("업데이트 확인 주기").items.map(\.title), ["매일", "매주", "매월"])
        XCTAssertEqual(try menu("언어").item(withTitle: "한국어")?.state, .on)
        XCTAssertEqual(Reminder.day.title, "24시간 후 다시 알림")
        try pick("traditionalChinese", in: menu("언어"))
        XCTAssertTrue(controller.prompts.first === prompt)
        XCTAssertEqual(host.rootView.title, "語言")
        prompt.resolve(true)
        let approved = await response.value
        XCTAssertTrue(approved)
        let chinese = try menu("檢查更新頻率")
        XCTAssertEqual(chinese.items.map(\.title), ["每天", "每週", "每月"])
        XCTAssertEqual(selected(chinese), ["weekly"])
        XCTAssertEqual(try selected(menu("語言")), ["traditionalChinese"])
        XCTAssertEqual(Reminder.day.title, "24 小時後提醒我")
        XCTAssertEqual(controller.interfaceLanguage, .traditionalChinese)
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
        XCTAssertEqual(reopened.interfaceLanguage, systemLanguage)
        XCTAssertEqual(try selected(menu(systemLanguage.text(.language))), ["system"])
        let frequency = try menu(systemLanguage.text(.frequency))
        try pick("daily", in: frequency)
        XCTAssertEqual(selected(frequency), ["daily"])
        XCTAssertEqual(reopened.checks.frequency, .daily)
    }
}
