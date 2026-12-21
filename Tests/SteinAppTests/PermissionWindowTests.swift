import AppKit
import ServiceManagement
import SteinCore
import XCTest
@testable import Stein

final class PermissionWindowTests: XCTestCase {
    @MainActor private func session(with monitor: PermissionMonitor) throws -> (Controller,PreferenceFile) {
        guard ProcessInfo.processInfo.environment["STEIN_TEST_APP_SESSIONS"] == "1" else {
            throw XCTSkip("Use a logged-in macOS session for window tests")
        }
        _ = NSApplication.shared
        let file = PreferenceFile(url:FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let controller = Controller(permissions:monitor,store:file)
        controller.installed = ["one","two"].map { Item(token:$0,version:"1") }
        return (controller,file)
    }

    @MainActor private func settle(_ condition: () -> Bool) async throws {
        let end = ContinuousClock.now.advanced(by:.seconds(2))
        while !condition() && ContinuousClock.now < end { try await Task.sleep(for:.milliseconds(10)) }
        XCTAssertTrue(condition())
    }

    @MainActor func testPickerConfirmationAlwaysReturnsHomeOrShowsPauseAndPreservesSelection() async throws {
        var requests = 0
        let monitor = PermissionMonitor(login:.init(hasPayload:{true},status:{.enabled},register:{XCTFail()}),
            probe:{ .undetermined },request:{ requests += 1; return true })
        let (ui,file) = try session(with:monitor)
        defer { ui.preferences = Preferences(); ui.hide() }
        XCTAssertTrue(ui.duringSetup)
        ui.present(.picker)
        let window = try XCTUnwrap(ui.main)
        try await settle { monitor.status.management == .undetermined }
        XCTAssertEqual(requests,0)
        ui.checked = Set(ui.installed.map(\.id))
        ui.confirmPicker()
        try await settle { requests == 1 }
        XCTAssertEqual(ui.screen,.home)
        XCTAssertFalse(ui.duringSetup)
        XCTAssertTrue(window === ui.main)
        XCTAssertEqual(try file.load().monitored,ui.checked)
        ui.present(.picker)
        ui.checked = [ui.installed[1].id]
        ui.confirmPicker()
        XCTAssertEqual(ui.screen,.home)
        XCTAssertEqual(try file.load().monitored,ui.checked)
        ui.present(.picker)
        ui.checked = []
        ui.confirmPicker()
        XCTAssertEqual(ui.screen,.paused)
        XCTAssertTrue(window === ui.main)
        XCTAssertFalse(monitor.active)
        XCTAssertTrue(try file.load().configured)
        XCTAssertFalse(try file.load().enabled)
        ui.closeMessage()
        XCTAssertEqual(ui.screen,.idle)
        XCTAssertNil(ui.main)
        XCTAssertFalse(monitor.active)
        XCTAssertEqual(NSApp.activationPolicy(),.accessory)
        XCTAssertEqual(requests,1)
    }

    @MainActor func testChangingTheSelectionDuringValidationCancelsTheClick() async throws {
        let monitor = PermissionMonitor(login:.init(hasPayload:{true},status:{.enabled},register:{XCTFail()}),
                                         probe:{ .allowed },request:{XCTFail(); return false})
        let (ui,file) = try session(with:monitor)
        defer { ui.preferences = Preferences(); ui.hide() }
        ui.preferences.confirm(ui.installed,selection:Set(ui.installed.map(\.id)))
        ui.available = ui.installed.map { Update($0,"2") }
        ui.checked = [ui.installed[0].id]
        ui.present(.selection)
        try await settle { monitor.canProceed }
        ui.startUpgrade()
        XCTAssertTrue(monitor.validating)
        ui.checked = [ui.installed[1].id]
        try await settle { !monitor.validating }
        XCTAssertEqual(ui.screen,.selection)
        XCTAssertFalse(ui.updating)
        XCTAssertFalse(try file.load().configured)
    }

    @MainActor func testNewIdentityRequestsItsOwnGrantFromResultsAndDoesNotResumeWithoutRetry() async throws {
        var requests = 0
        var permission = AppManagement.undetermined
        let monitor = PermissionMonitor(login:.init(hasPayload:{true},status:{.enabled},register:{XCTFail()}),
            interval:0.05,probe:{ .allowed },request:{ XCTFail(); return false },
            updaterProbe:{ mayRequest in
                if mayRequest { requests += 1 }
                return permission
            })
        let (ui,_) = try session(with:monitor)
        defer { ui.preferences = Preferences(); ui.hide() }
        let app = Item(kind:.cask,token:"stein",tap:SteinComponent.tap,version:"0.5.0")
        let helper = Item(kind:.cask,token:"stein-updater",tap:SteinComponent.tap,version:"0.5.0")
        ui.preferences.confirm([app,helper],selection:[app.id])
        let pending = Update(app,"0.5.1")
        ui.batch = .example([(Update(helper,"0.5.1"),.verified),(pending,.failed("grant required"))])
        ui.present(.progress)
        try await settle { requests > 0 }
        XCTAssertFalse(monitor.canProceed)
        permission = .allowed
        try await settle { monitor.canProceed }
        XCTAssertEqual(ui.batch.failures,[pending])
        XCTAssertFalse(ui.updating)
        XCTAssertEqual(ui.screen,.progress)
    }

    @MainActor func testRevocationBlocksManualCheckBackgroundOfferAndRetryBeforeStartingWork() async throws {
        var access = AppManagement.allowed
        let monitor = PermissionMonitor(login:.init(hasPayload:{true},status:{.enabled},register:{XCTFail()}),
                                         probe:{ access },request:{XCTFail(); return false})
        let (ui,file) = try session(with:monitor)
        defer { ui.preferences = Preferences(); ui.hide() }
        let item = ui.installed[0]
        ui.checked = [item.id]
        ui.preferences.confirm(ui.installed,selection:ui.checked)
        let update = Update(item,"2")
        ui.available = [update]
        ui.batch = .example([(update,.failed("fixture"))])
        for page in [Screen.home,.selection,.progress] {
            access = .allowed
            ui.present(page)
            try await settle { monitor.canProceed }
            access = .denied
            if page == .home { ui.checkManually() }
            else { ui.startUpgrade(retry:page == .progress) }
            try await settle { monitor.status.management == .denied && !monitor.validating }
            XCTAssertEqual(ui.screen,page)
            XCTAssertFalse(ui.updating)
            XCTAssertEqual(ui.batch.failures,[update])
            XCTAssertFalse(try file.load().configured)
        }
    }
}
