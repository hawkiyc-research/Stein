import XCTest
import AppKit
@testable import Stein
@testable import SteinCore

/// Opt in only from a logged-in desktop. No Homebrew actions or existing app targets.
final class SessionTests: XCTestCase {
    private static func fixture(id: String) throws -> URL {
        let fm = FileManager.default
        let folder = try fm.url(for:.itemReplacementDirectory,in:.userDomainMask,
                                appropriateFor:fm.temporaryDirectory,create:true)
        let root = folder.appendingPathComponent("SessionFixture.app",isDirectory:true)
        let mac = root.appendingPathComponent("Contents/MacOS")
        try fm.createDirectory(at:mac,withIntermediateDirectories:true)
        let metadata: [String:Any] = ["CFBundleIdentifier":id,"CFBundleName":"Stein Test Fixture",
            "CFBundleExecutable":"SessionFixture","CFBundlePackageType":"APPL","CFBundleVersion":"1",
            "CFBundleShortVersionString":"1.0","LSUIElement":true,"LSMultipleInstancesProhibited":false]
        try PropertyListSerialization.data(fromPropertyList:metadata,format:.xml,options:0)
            .write(to:root.appendingPathComponent("Contents/Info.plist"))
        let source = URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Fixtures/SteinSession.swift")
        for (tool,args) in [("xcrun",["swiftc",source.path,"-o",mac.appendingPathComponent("SessionFixture").path]),
                            ("codesign",["--force","--sign","-",root.path])] {
            let task = Process()
            task.executableURL = URL(fileURLWithPath:"/usr/bin/" + tool)
            task.arguments = args
            try task.run()
            task.waitUntilExit()
            guard task.terminationStatus == 0 else { throw SteinError("Fixture build failed · " + tool) }
        }
        return root.resolvingSymlinksInPath()
    }

    @MainActor func testTwoLiveInstancesAndVerifiedRelaunch() async throws {
        guard ProcessInfo.processInfo.environment["STEIN_TEST_APP_SESSIONS"] == "1" else {
            throw XCTSkip("Opt-in AppKit lifecycle test")
        }
        let id = "app.stein.fixture." + UUID().uuidString
        let root = try await Task.detached { try Self.fixture(id:id) }.value
        let item = Item(kind:.cask,token:"session-fixture",version:"1",paths:[root.path],bundleIDs:[id])
        let controller = Controller()
        let options = NSWorkspace.OpenConfiguration()
        options.activates = false
        options.createsNewApplicationInstance = true
        options.addsToRecentItems = false
        func instances() -> [NSRunningApplication] {
            NSRunningApplication.runningApplications(withBundleIdentifier:id).filter {
                $0.bundleURL?.resolvingSymlinksInPath().path == root.path && !$0.isTerminated
            }
        }
        func waitFor(_ count: Int) async throws {
            let end = ContinuousClock.now.advanced(by:.seconds(8))
            while ContinuousClock.now < end {
                if instances().count == count && instances().allSatisfy(\.isFinishedLaunching) { return }
                try await Task.sleep(for:.milliseconds(100))
            }
            throw SteinError("Expected \(count) fixture processes, saw \(instances().count)")
        }
        defer { for instance in instances() { _ = instance.terminate() } }
        let first = try await NSWorkspace.shared.openApplication(at:root,configuration:options)
        try await waitFor(1)
        let original = AppInstance(pid:first.processIdentifier,started:first.launchDate,path:root.path,
                                   identifier:id,executable:try XCTUnwrap(first.executableURL).resolvingSymlinksInPath().path)
        let second = try await NSWorkspace.shared.openApplication(at:root,configuration:options)
        try await waitFor(2)
        XCTAssertFalse(try ProcessTable.singleOwner(original))
        let held = await controller.quit(item,approved:original)
        XCTAssertEqual(held,.keepSessions)
        XCTAssertEqual(instances().count,2)
        XCTAssertTrue(second.terminate())
        try await waitFor(1)
        let until = ContinuousClock.now.advanced(by:.seconds(3))
        while try !ProcessTable.singleOwner(original), ContinuousClock.now < until {
            try await Task.sleep(for:.milliseconds(100))
        }
        var path = [CChar](repeating:0,count:4096)
        XCTAssertGreaterThan(proc_pidpath(original.pid,&path,4096),0)
        XCTAssertEqual(URL(fileURLWithPath:String(cString:path)).resolvingSymlinksInPath().path,original.executable)
        XCTAssertNotNil(try ProcessTable.snapshot([item])[item.id])
        XCTAssertTrue(try ProcessTable.singleOwner(original))
        let action = await controller.quit(item,approved:original)
        guard case .closed(let closed) = action else { return XCTFail("Unconfirmed quit: \(action)") }
        try await waitFor(0)
        let request = ReopenRequest(item:item,original:closed,upgraded:false)
        let warnings = await controller.reopen([request])
        XCTAssertTrue(warnings.isEmpty,warnings.description)
        try await waitFor(1)
        let reopened = try XCTUnwrap(instances().first)
        XCTAssertNotEqual(reopened.processIdentifier,original.pid)
        let repeatWarnings = await controller.reopen([request])
        XCTAssertTrue(repeatWarnings.isEmpty,repeatWarnings.description)
        XCTAssertEqual(instances().map(\.processIdentifier),[reopened.processIdentifier])
        XCTAssertTrue(reopened.terminate())
        try await waitFor(0)
    }
}
