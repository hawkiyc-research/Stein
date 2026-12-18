import XCTest
@testable import Stein
import SteinCore

final class QuitCheckTests: XCTestCase {
    private let item = Item(kind:.cask,token:"abc",version:"1",paths:["/Apps/abc.app"])
    private let first = AppInstance(pid:11,started:Date(timeIntervalSince1970:10),
                                    path:"/Apps/abc.app",identifier:"abc",executable:"/Apps/abc.app/Contents/MacOS/abc")
    private let second = AppInstance(pid:22,started:Date(timeIntervalSince1970:20),
                                     path:"/Apps/abc.app",identifier:"abc",executable:"/Apps/abc.app/Contents/MacOS/abc")
    private var approval: QuitApproval {
        QuitApproval(owners:[first,second],family:[first.pid:first.started!,second.pid:second.started!])
    }
    private var exiting: AppInstance {
        AppInstance(pid:first.pid,started:nil,path:first.path,identifier:"",executable:"")
    }
    private func evaluate(_ apps: [AppInstance], live: [Int32:Date], missing: Set<Int32> = []) -> QuitCheck {
        QuitCheck.evaluate(approval,item:item,requested:[first],apps:apps,live:live,unreadable:missing)
    }

    @MainActor func testApprovedExitBetweenKernelAndAppKitSamplesMustBeConfirmed() async {
        // The original check rejected this snapshot before quitting the second owner.
        let rows = [exiting,second]
        XCTAssertEqual(AppSessions.classify(rows,item:item),.ambiguous)
        XCTAssertEqual(evaluate(rows,live:approval.family),.exiting)
        var reads = 0
        let outcome = await QuitCheck.confirm(until:.now.advanced(by:.seconds(1))) {
            reads += 1
            if reads == 1 { return self.evaluate(rows,live:self.approval.family) }
            return self.evaluate([self.second],live:[self.second.pid:self.second.started!])
        }
        XCTAssertEqual(outcome,.confirmed)
        XCTAssertEqual(reads,2)
    }

    func testMissingStartAloneAlsoRequiresAFreshRead() {
        let stale = AppInstance(pid:first.pid,started:nil,path:first.path,
                                identifier:first.identifier,executable:first.executable)
        XCTAssertEqual(evaluate([stale,second],live:[second.pid:second.started!]),.exiting)
        XCTAssertEqual(QuitCheck.evaluate(approval,item:item,requested:[],apps:[stale,second],
                                          live:approval.family,unreadable:[]),.unreadable)
    }

    func testPartialProcessScanCannotConcealUnknownOrReusedPID() {
        let live = [second.pid:second.started!]
        XCTAssertEqual(evaluate([second],live:live,missing:[first.pid]),.exiting)
        XCTAssertEqual(evaluate([second],live:live,missing:[second.pid]),.unreadable)
        XCTAssertEqual(evaluate([second],live:live,missing:[first.pid,33]),.unreadable)
        XCTAssertEqual(evaluate([second],live:[33:second.started!],missing:[first.pid]),.changed)
        XCTAssertEqual(evaluate([exiting,second],live:[first.pid:second.started!]),.changed)
        let conflicting = AppInstance(pid:first.pid,started:nil,path:"/Other/abc.app",
                                      identifier:first.identifier,executable:"")
        XCTAssertEqual(evaluate([conflicting,second],live:live),.unreadable)
    }

    @MainActor func testNewOwnerDuringRecheckStopsImmediately() async {
        let new = AppInstance(pid:33,started:Date(timeIntervalSince1970:30),
                              path:first.path,identifier:first.identifier,executable:first.executable)
        XCTAssertEqual(evaluate([exiting,second,new],live:approval.family),.changed)
        var reads = 0
        let result = await QuitCheck.confirm(until:.now.advanced(by:.seconds(1))) {
            reads += 1
            if reads == 1 { return .exiting }
            return self.evaluate([self.second,new],live:self.approval.family)
        }
        XCTAssertEqual(result,.changed)
        XCTAssertEqual(reads,2)
    }

    @MainActor func testUnresolvedIdentityDoesNotExtendDeadlineOrAuthorizeAnExit() async {
        var reads = 0
        let expired = await QuitCheck.confirm(until:.now) {
            reads += 1
            return .exiting
        }
        XCTAssertEqual(expired,.unreadable)
        XCTAssertEqual(reads,1)
        let missing = await QuitCheck.confirm(until:.now.advanced(by:.seconds(3))) {
            reads += 1
            return .exiting
        }
        XCTAssertEqual(missing,.unreadable)
        XCTAssertGreaterThan(reads,1)
        XCTAssertLessThanOrEqual(reads,12)
    }

    @MainActor func testCancellationNeverConfirmsObservation() async {
        let task = Task { @MainActor in
            await QuitCheck.confirm(until:.now.advanced(by:.seconds(1))) {
                withUnsafeCurrentTask { $0?.cancel() }
                return .confirmed
            }
        }
        let result = await task.value
        XCTAssertEqual(result,.cancelled)
    }
}
