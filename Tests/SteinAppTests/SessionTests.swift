import SteinLocalization
import XCTest
import AppKit
@testable import Stein
@testable import SteinCore
@testable import SteinBridge

/// Opt in only from a logged-in desktop. No Homebrew actions or existing app targets.
final class SessionTests: XCTestCase {
    private static func fixture(id: String, helpers: Bool = false) throws -> URL {
        let fm = FileManager.default
        let folder = try fm.url(for:.itemReplacementDirectory,in:.userDomainMask,
                                appropriateFor:fm.temporaryDirectory,create:true)
        let root = folder.appendingPathComponent("abc.app",isDirectory:true)
        let source = URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Fixtures/SteinSession.swift")
        func run(_ tool: String, _ args: [String]) throws {
            let task = Process()
            task.executableURL = URL(fileURLWithPath:"/usr/bin/" + tool)
            task.arguments = args
            try task.run()
            task.waitUntilExit()
            guard task.terminationStatus == 0 else { throw SteinError("Fixture build failed · " + tool) }
        }
        let binary = folder.appendingPathComponent("Fixture")
        try run("xcrun",["swiftc",source.path,"-o",binary.path])
        func build(_ bundle: URL, _ identifier: String) throws {
            let mac = bundle.appendingPathComponent("Contents/MacOS")
            try fm.createDirectory(at:mac,withIntermediateDirectories:true)
            let metadata: [String:Any] = ["CFBundleIdentifier":identifier,"CFBundleName":"Stein Test Fixture",
                "CFBundleExecutable":"SessionFixture","CFBundlePackageType":"APPL","CFBundleVersion":"1",
                "CFBundleShortVersionString":"1.0","LSUIElement":true,"LSMultipleInstancesProhibited":false]
            try PropertyListSerialization.data(fromPropertyList:metadata,format:.xml,options:0)
                .write(to:bundle.appendingPathComponent("Contents/Info.plist"))
            try fm.copyItem(at:binary,to:mac.appendingPathComponent("SessionFixture"))
            try run("codesign",["--force","--sign","-",bundle.path])
        }
        if helpers {
            try build(root.appendingPathComponent("Contents/Helpers/abc_helper_0.app"),id + ".child0")
            try build(folder.appendingPathComponent("abc_helper_1.app"),id + ".child1")
        }
        // The outer signature must seal the already signed nested code.
        try build(root,id)
        return root.resolvingSymlinksInPath()
    }

    private func requireDesktop() throws {
        guard ProcessInfo.processInfo.environment["STEIN_TEST_APP_SESSIONS"] == "1" else {
            throw XCTSkip("Opt-in AppKit lifecycle test")
        }
    }

    @MainActor private func start(_ url: URL, arguments: [String] = []) async throws -> NSRunningApplication {
        let options = NSWorkspace.OpenConfiguration()
        options.activates = false
        options.createsNewApplicationInstance = true
        options.addsToRecentItems = false
        options.arguments = arguments
        let app = try await NSWorkspace.shared.openApplication(at:url,configuration:options)
        guard app.bundleURL?.resolvingSymlinksInPath() == url.resolvingSymlinksInPath() ||
                app.bundleURL?.resolvingSymlinksInPath().path == url.path else { throw SteinError("Unexpected test path") }
        let limit = ContinuousClock.now.advanced(by:.seconds(5))
        while !app.isFinishedLaunching && ContinuousClock.now < limit { try await Task.sleep(for:.milliseconds(50)) }
        return app
    }

    @MainActor func testHandoffDetectsRealSecondInstanceAndWaitsForNormalExit() async throws {
        try requireDesktop()
        let id = "app.stein.fixture." + UUID().uuidString
        let root = try await Task.detached { try Self.fixture(id:id) }.value
        let peer = try await start(root)
        defer { if !peer.isTerminated { _ = peer.terminate() } }
        let other = try await start(root)
        defer { if !other.isTerminated { _ = other.terminate() } }
        let listed = {
            NSRunningApplication.runningApplications(withBundleIdentifier:id)
                .filter { !$0.isTerminated }.map(\.processIdentifier)
        }
        XCTAssertNotEqual(peer.processIdentifier,other.processIdentifier)
        XCTAssertEqual(Set(listed()),[peer.processIdentifier,other.processIdentifier])
        do {
            try await Pair.waitForExit(pid:peer.processIdentifier,component:.application,timeout:2,listed:listed)
            XCTFail("The second live instance must block the handoff")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("PID \(other.processIdentifier)"))
            XCTAssertFalse(peer.isTerminated)
            XCTAssertFalse(other.isTerminated)
        }
        XCTAssertTrue(other.terminate())
        let limit = ContinuousClock.now.advanced(by:.seconds(5))
        while !other.isTerminated && ContinuousClock.now < limit { try await Task.sleep(for:.milliseconds(20)) }
        XCTAssertTrue(other.isTerminated)
        XCTAssertTrue(peer.terminate())
        try await Pair.waitForExit(pid:peer.processIdentifier,component:.application,timeout:5,listed:listed)
        XCTAssertTrue(listed().isEmpty)
        XCTAssertTrue(peer.isTerminated)
    }

    @MainActor func testNestedAndSiblingHelpersThenOneRefusal() async throws {
        try requireDesktop()
        let id = "app.stein.fixture." + UUID().uuidString
        let root = try await Task.detached { try Self.fixture(id:id,helpers:true) }.value
        let nested = root.appendingPathComponent("Contents/Helpers/abc_helper_0.app")
        let sibling = root.deletingLastPathComponent().appendingPathComponent("abc_helper_1.app")
        let item = Item(kind:.cask,token:"abc",version:"1",paths:[root.path,sibling.path],bundleIDs:[id,id + ".child1"])
        let ui = Controller()
        var owned = [NSRunningApplication]()
        defer { for app in owned where !app.isTerminated { _ = app.terminate() } }
        for refuse in [false,true] {
            let main = try await start(root)
            owned.append(main)
            let child = try await start(nested)
            owned.append(child)
            let second = try await start(sibling,arguments:refuse ? ["--refuse-once"] : [])
            owned.append(second)
            let approvals = await ui.approvals(for:[item])
            let approval = try XCTUnwrap(approvals[item.id])
            XCTAssertEqual(approval.owners.count,1)
            XCTAssertEqual(approval.helpers.count,2)
            let unrelated = Item(kind:.cask,token:"abc",version:"1",paths:[root.path],bundleIDs:[id])
            let allowed = try await ClosedApp.verifiedHelpers(approval.helpers,item:unrelated)
            XCTAssertEqual(allowed.map(\.pid),[child.processIdentifier])
            let result: ExitOutcome
            if refuse && ProcessInfo.processInfo.environment["STEIN_TEST_QUIT_DEADLINE"] == "1" {
                // Run the production path on demand. The fixture must outlive the entire deadline.
                let start = ContinuousClock.now
                result = await ui.quit(item,approved:approval)
                let elapsed = start.duration(to:.now)
                XCTAssertGreaterThanOrEqual(elapsed,.seconds(90))
                XCTAssertLessThan(elapsed,.seconds(100))
                print("Helper refusal, shared app deadline elapsed \(elapsed)")
            } else {
                result = await ui.quit(item,approved:approval,timeout:.seconds(4))
            }
            XCTAssertTrue(main.isTerminated)
            XCTAssertTrue(child.isTerminated)
            if refuse {
                guard case .residual(let closed,_) = result else { return XCTFail(result.message) }
                XCTAssertFalse(second.isTerminated)
                XCTAssertTrue(result.message.contains("abc_helper_1.app"))
                XCTAssertTrue(result.message.contains("PID \(second.processIdentifier)"))
                XCTAssertFalse(result.message.contains("abc_helper_0.app"))
                let request = ReopenRequest(item:item,original:closed,upgraded:false)
                let warnings = await ui.reopen([request,request])
                // openApplication can finish before the process list publishes the new PID.
                // Fail on duplicates immediately, and never retry the launch itself.
                let deadline = ContinuousClock.now.advanced(by:.seconds(8))
                var live = [NSRunningApplication]()
                repeat {
                    live = NSRunningApplication.runningApplications(withBundleIdentifier:id).filter {
                        !$0.isTerminated && $0.bundleURL?.resolvingSymlinksInPath().path == root.path
                    }
                    if live.count > 1 || live.first?.isFinishedLaunching == true { break }
                    try await Task.sleep(for:.milliseconds(50))
                } while ContinuousClock.now < deadline
                owned += live
                XCTAssertTrue(warnings.isEmpty,warnings.description)
                XCTAssertEqual(live.count,1)
                let reopened = try XCTUnwrap(live.first)
                XCTAssertTrue(reopened.isFinishedLaunching)
                XCTAssertNotEqual(reopened.processIdentifier,main.processIdentifier)
                XCTAssertNotNil(ProcessTable.member(reopened.processIdentifier))
                XCTAssertFalse(second.isTerminated)
            } else {
                guard case .closed = result else { return XCTFail(result.message) }
                XCTAssertTrue(second.isTerminated)
            }
        }
    }

    @MainActor func testNewInstanceDuringPendingQuitStopsTheOperation() async throws {
        try requireDesktop()
        let id = "app.stein.fixture." + UUID().uuidString
        let root = try await Task.detached { try Self.fixture(id:id) }.value
        let item = Item(kind:.cask,token:"abc",version:"1",paths:[root.path],bundleIDs:[id])
        let ui = Controller()
        let marker = root.deletingLastPathComponent().appendingPathComponent("waiting")
        let first = try await start(root,arguments:["--delay-quit",marker.path])
        defer { if !first.isTerminated { _ = first.terminate() } }
        let data = await ui.approvals(for:[item])
        let approval = try XCTUnwrap(data[item.id])
        let operation = Task { await ui.quit(item,approved:approval,timeout:.seconds(6)) }
        let limit = ContinuousClock.now.advanced(by:.seconds(4))
        while !FileManager.default.fileExists(atPath:marker.path), ContinuousClock.now < limit {
            try await Task.sleep(for:.milliseconds(50))
        }
        XCTAssertTrue(FileManager.default.fileExists(atPath:marker.path))
        let second = try await start(root)
        defer { if !second.isTerminated { _ = second.terminate() } }
        let result = await operation.value
        XCTAssertEqual(result,.keepSessions)
        XCTAssertFalse(second.isTerminated)
    }

    func testBackendCanRegisterAChildButUnrelatedTreesAreNotApproved() {
        let start = Date()
        let owner = AppInstance(pid:4,started:start,path:"/Example.app",identifier:"example",executable:"run")
        var tree = [Int32(3):ProcessTable.Member(parent:1,started:start),
                    4:.init(parent:3,started:start),5:.init(parent:3,started:start)]
        XCTAssertEqual(ProcessTable.family(tree,owners:[owner])?.count,3)
        tree[6] = .init(parent:1,started:start)
        XCTAssertNil(ProcessTable.family(tree,owners:[owner]))
    }

    @MainActor func testReadOnlyDockerGrouping() async throws {
        guard ProcessInfo.processInfo.environment["STEIN_TEST_LOCAL_DOCKER"] == "1",
              !NSRunningApplication.runningApplications(withBundleIdentifier:"com.docker.docker").isEmpty
        else { throw XCTSkip("Opt-in check of already running Docker") }
        let item = Item(kind:.cask,token:"docker-desktop",version:"1",paths:["/Applications/Docker.app"],
                        bundleIDs:["com.docker.docker","com.electron.dockerdesktop"])
        let approvals = await Controller().approvals(for:[item])
        let snapshot = try XCTUnwrap(approvals[item.id])
        XCTAssertFalse(snapshot.owners.isEmpty)
        XCTAssertGreaterThanOrEqual(snapshot.family.count,snapshot.owners.count)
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
        @discardableResult func waitFor(_ count: Int) async throws -> [NSRunningApplication] {
            let end = ContinuousClock.now.advanced(by:.seconds(8))
            while ContinuousClock.now < end {
                // Check and return the same snapshot. A second lookup can observe a different app set.
                let live = instances()
                if live.count == count && live.allSatisfy({
                    $0.isFinishedLaunching && ProcessTable.member($0.processIdentifier) != nil
                }) { return live }
                try await Task.sleep(for:.milliseconds(100))
            }
            throw SteinError("Expected \(count) fixture processes, saw \(instances().count)")
        }
        defer { for instance in instances() { _ = instance.terminate() } }
        // The same fixture and launch registration must be idle before the next cycle.
        let rounds = Int(ProcessInfo.processInfo.environment["STEIN_TEST_SESSION_ROUNDS"] ?? "1") ?? 1
        for round in 1...min(max(rounds,1),40) {
            let first = try await NSWorkspace.shared.openApplication(at:root,configuration:options)
            try await waitFor(1)
            let before = await controller.approvals(for:[item])
            let firstApproval = try XCTUnwrap(before[item.id])
            let original = try XCTUnwrap(firstApproval.owners.first)
            XCTAssertEqual(original.pid,first.processIdentifier)
            let second = try await NSWorkspace.shared.openApplication(at:root,configuration:options)
            try await waitFor(2)
            let held = await controller.quit(item,approved:firstApproval)
            XCTAssertEqual(held,.keepSessions)
            XCTAssertEqual(instances().count,2)
            XCTAssertFalse(second.isTerminated)
            let after = await controller.approvals(for:[item])
            let group = try XCTUnwrap(after[item.id])
            XCTAssertEqual(group.owners.count,2)
            let message = Controller.quitMessage(item,approved:group)
            XCTAssertTrue(message.contains("2"))
            XCTAssertTrue(message.contains(tr(.saveBeforeQuit(Policy.quitTimeoutText))))
            XCTAssertTrue(message.contains(tr(.reopenOnce)))
            XCTAssertNotNil(try ProcessTable.snapshot([item])[item.id])
            let action = await controller.quit(item,approved:group)
            guard case .closed(let closed) = action else { return XCTFail("Round \(round) unconfirmed quit: \(action)") }
            try await waitFor(0)
            let request = ReopenRequest(item:item,original:closed,upgraded:false)
            let warnings = await controller.reopen([request])
            XCTAssertTrue(warnings.isEmpty,warnings.description)
            let live = try await waitFor(1)
            let reopened = try XCTUnwrap(live.first)
            XCTAssertNotEqual(reopened.processIdentifier,original.pid)
            XCTAssertNotEqual(reopened.processIdentifier,second.processIdentifier)
            let repeatWarnings = await controller.reopen([request])
            XCTAssertTrue(repeatWarnings.isEmpty,repeatWarnings.description)
            XCTAssertEqual(instances().map(\.processIdentifier),[reopened.processIdentifier])
            let single = await controller.approvals(for:[item])
            let outcome = await controller.quit(item,approved:try XCTUnwrap(single[item.id]))
            XCTAssertEqual(outcome,.closed(closed))
            try await waitFor(0)
        }
    }
}
