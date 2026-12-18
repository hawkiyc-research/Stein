import XCTest
@testable import SteinCore

final class DesktopStopTests: XCTestCase {
    func testDesktopUsesSignedBundledStopOnly() throws {
        let item = Item(kind:.cask,token:"docker-desktop",version:"1",bundleIDs:["com.docker.docker"])
        XCTAssertTrue(DesktopStop.handles(item))
        XCTAssertFalse(DesktopStop.handles(Item(token:"docker",version:"1")))
        XCTAssertFalse(DesktopStop.handles(Item(kind:.cask,token:"other",version:"1")))
        XCTAssertNil(DesktopStop.executable(in:URL(fileURLWithPath:"/System/Applications/Calendar.app")))
        XCTAssertEqual(DesktopStop.arguments,["desktop","stop","--timeout","60"])
        let root = URL(fileURLWithPath:"/Applications/Docker.app")
        if ProcessInfo.processInfo.environment["STEIN_TEST_LOCAL_DOCKER"] == "1" {
            let binary = try XCTUnwrap(DesktopStop.executable(in:root))
            let task = DesktopStop.process(for:binary)
            XCTAssertFalse(task.isRunning)
            XCTAssertEqual(task.arguments,DesktopStop.arguments)
        }
    }
    func testTimeoutNamesRemainingProcessesWithoutGuessingAboutDialogs() {
        let result = ExitOutcome.remaining(["docker-agent","Docker Desktop"],timedOut:true)
        XCTAssertTrue(result.message.contains("docker-agent"))
        XCTAssertTrue(result.message.contains("Docker Desktop"))
        XCTAssertFalse(result.message.contains("儲存"))
        XCTAssertFalse(result.message.lowercased().contains("save"))
    }
}
