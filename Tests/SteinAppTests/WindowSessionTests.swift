import AppKit
import XCTest
import SteinCore
import SteinAuthorization
@testable import Stein

// XCTest can start as a command-line process. Allow its windows without
// registering the runner as an ordinary Dock application or activating it.
@MainActor func prepareWindowTestHost() throws {
    guard ProcessInfo.processInfo.environment["STEIN_TEST_APP_SESSIONS"] == "1" else {
        throw XCTSkip("Use a logged-in macOS session for window tests")
    }
    let application = NSApplication.shared
    if application.activationPolicy() != .accessory {
        guard application.setActivationPolicy(.accessory) else {
            throw SteinError("Could not configure the XCTest window host")
        }
    }
}

final class WindowSessionTests: XCTestCase {
    @MainActor private func windowSession() throws -> Controller {
        try prepareWindowTestHost()
        return Controller()
    }

    @MainActor func testWindowCyclesKeepTestRunnerOutOfDock() throws {
        let controller = try windowSession()
        defer { controller.hide() }
        let wasActive = NSApp.isActive
        for page in [Screen.home, .selection, .progress] {
            controller.present(page)
            let window = try XCTUnwrap(controller.main)
            XCTAssertTrue(window.isVisible)
            XCTAssertEqual(NSApp.activationPolicy(),.accessory)
            XCTAssertEqual(NSApp.isActive,wasActive)
            XCTAssertFalse(controller.applicationShouldHandleReopen(NSApp,hasVisibleWindows:true))
            XCTAssertEqual(NSApp.activationPolicy(),.accessory)
            XCTAssertEqual(NSApp.isActive,wasActive)
            controller.hide()
            XCTAssertFalse(window.isVisible)
            XCTAssertEqual(NSApp.activationPolicy(),.accessory)
        }
    }

    @MainActor func testNavigationAndDockReopenKeepOneWindowUntilBackground() async throws {
        let controller = try windowSession()
        defer { controller.hide() }
        controller.present(.home)
        let first = try XCTUnwrap(controller.main)
        let originalID = first.windowNumber
        XCTAssertGreaterThan(originalID,0)
        for page in [Screen.loading,.picker,.checking,.selection,.reminder,.progress,.current,.error] {
            controller.present(page)
            XCTAssertTrue(controller.main === first)
            XCTAssertEqual(controller.main?.windowNumber,originalID)
            XCTAssertEqual(controller.screen,page)
            XCTAssertEqual(first.styleMask.contains(.resizable),[Screen.picker,.selection,.progress,.error].contains(page))
            XCTAssertTrue(first.collectionBehavior.contains(.managed))
            XCTAssertFalse(first.collectionBehavior.contains(.moveToActiveSpace))
            XCTAssertFalse(first.collectionBehavior.contains(.canJoinAllSpaces))
            XCTAssertFalse(controller.applicationShouldHandleReopen(NSApp,hasVisibleWindows:false))
            XCTAssertTrue(controller.main === first)
        }
        controller.hide()
        XCTAssertNil(controller.main)
        XCTAssertFalse(first.isVisible)
        controller.present(.home)
        XCTAssertFalse(controller.main === first)
    }

    @MainActor func testUpdatePromptsStayAttachedAndDismissInReverseOrder() async throws {
        let controller = try windowSession()
        controller.present(.progress)
        defer { controller.hide() }
        let first = try XCTUnwrap(controller.main)
        func ask() async -> Bool {
            await controller.ask { PromptText(title:"Window test",message:"Test only",detail:"",negative:"Cancel",positive:"OK") }
        }
        let task = Task { @MainActor in await ask() }
        await Task.yield()
        let task2 = Task { @MainActor in await ask() }
        for _ in 0..<80 where controller.prompts.count != 2 { try await Task.sleep(for:.milliseconds(25)) }
        defer { for prompt in controller.prompts.reversed() { prompt.resolve(false) } }
        XCTAssertEqual(controller.prompts.count,2)
        let last = try XCTUnwrap(controller.prompts.last)
        XCTAssertEqual(first.childWindows?.count,2)
        for prompt in controller.prompts {
            XCTAssertTrue(prompt.window.parent === first)
            XCTAssertFalse(prompt.window.collectionBehavior.contains(.moveToActiveSpace))
            XCTAssertFalse(prompt.window.collectionBehavior.contains(.canJoinAllSpaces))
        }
        last.resolve(false)
        XCTAssertNil(last.window.parent)
        let remaining = try XCTUnwrap(controller.prompts.last)
        XCTAssertTrue(remaining.window.parent === first)
        remaining.resolve(false)
        let responses = await [task.value,task2.value]
        XCTAssertEqual(responses,[false,false])
        XCTAssertTrue(first.childWindows?.isEmpty ?? true)
    }

    @MainActor func testWaitingForAuthorizationReactivatesOnlyTheCurrentHelperWithoutAnotherSteinWindow() async throws {
        let controller = try windowSession()
        let mainPID = getpid()
        var activations = [pid_t]()
        let ui = AuthorizationWindows(verify:{ pid,brew in pid == mainPID && brew == mainPID },
                                      bringForward:{ pid,channel in activations.append(pid); return channel.requestFront(for:pid) })
        controller.authorizationWindows = ui
        let update = Update(Item(kind:.cask,token:"fixture",version:"1"),"2")
        controller.batch = .example([(update,.working)])
        controller.updating = true
        controller.present(.progress)
        defer { controller.updating = false; controller.hide() }
        let main = try XCTUnwrap(controller.main)
        let signal = try XCTUnwrap(PromptChannel(UUID()))
        let peer = try XCTUnwrap(PromptChannel(signal.id))
        ui.handle(.started(signal,item:"fixture",kind:.cask,brewPID:mainPID),on:controller)
        var recalled = false
        let observer = try XCTUnwrap(peer.observeFront { recalled = true })
        defer { withExtendedLifetime(observer) {} }
        let originalWindows = Set(NSApp.windows.filter(\.isVisible).map(\.windowNumber))
        XCTAssertNil(controller.pendingAuthorization)
        XCTAssertTrue(peer.announce())
        for _ in 0..<80 where controller.pendingAuthorization == nil { try await Task.sleep(for:.milliseconds(25)) }
        XCTAssertEqual(controller.pendingAuthorization,update.id)
        XCTAssertTrue(ui.reveal())
        XCTAssertTrue(ui.reveal())
        XCTAssertEqual(activations,[mainPID,mainPID])
        for _ in 0..<80 where !recalled { try await Task.sleep(for:.milliseconds(25)) }
        XCTAssertTrue(recalled)
        XCTAssertTrue(main === controller.main)
        XCTAssertEqual(originalWindows,Set(NSApp.windows.filter(\.isVisible).map(\.windowNumber)))
        ui.handle(.finished(UUID()),on:controller)
        XCTAssertEqual(controller.pendingAuthorization,update.id)
        peer.withdraw()
        XCTAssertFalse(ui.reveal())
        for _ in 0..<80 where controller.pendingAuthorization != nil { try await Task.sleep(for:.milliseconds(25)) }
        XCTAssertNil(controller.pendingAuthorization)
        XCTAssertTrue(peer.announce())
        for _ in 0..<80 where controller.pendingAuthorization == nil { try await Task.sleep(for:.milliseconds(25)) }
        XCTAssertTrue(ui.reveal())
        ui.handle(.finished(signal.id),on:controller)
        XCTAssertNil(controller.pendingAuthorization)
        XCTAssertFalse(ui.reveal())
        XCTAssertEqual(activations,[mainPID,mainPID,mainPID])
        peer.withdraw()
        XCTAssertTrue(main.isVisible)
    }

    @MainActor func testNoAuthorizationWindowForUnverifiedOrUnrelatedRequest() async throws {
        let controller = try windowSession()
        let ui = controller.authorizationWindows
        let item = Update(Item(kind:.cask,token:"fixture",version:"1"),"2")
        controller.batch = .example([(item,.working)])
        controller.updating = true
        controller.present(.progress)
        defer { controller.updating = false; controller.hide() }
        let session = try XCTUnwrap(PromptChannel(UUID()))
        XCTAssertTrue(session.announce())
        ui.handle(.started(session,item:"unrelated",kind:.cask,brewPID:getpid()),on:controller)
        XCTAssertNil(controller.pendingAuthorization)
        ui.handle(.started(session,item:"fixture",kind:.formula,brewPID:getpid()),on:controller)
        XCTAssertNil(controller.pendingAuthorization)
        ui.handle(.started(session,item:"fixture",kind:.cask,brewPID:getpid()),on:controller)
        XCTAssertNil(controller.pendingAuthorization)
        XCTAssertFalse(ui.reveal())
        session.withdraw()
    }
}
