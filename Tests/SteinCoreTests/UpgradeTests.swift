import SteinLocalization
import XCTest
@testable import SteinCore

private let f = Item(token: "f", version: "1")
private let a = Item(token: "a", version: "1", dependencies: [f.dependencyKey])
private let b = Item(token: "b", version: "1", dependencies: [f.dependencyKey])
private let e = Item(token: "e", version: "1")
private let all = [a,b,e,f]
private let monitor = Set(all.map(\.id))

private actor Store: UpgradeService {
    var attempted: [String] = []
    var done = Set<String>()
    let timeout: String?
    let touch: Bool
    let partial: Bool
    let manual: String?
    let cancelled: String?
    init(timeout: String? = nil, touch: Bool = true, partial: Bool = false, manual: String? = nil, cancelled: String? = nil) {
        self.cancelled = cancelled
        self.manual = manual
        self.timeout = timeout; self.touch = touch; self.partial = partial
    }
    func markInstalled(_ ids: Set<String>) { done.formUnion(ids) }
    func read() -> [Item] {
        all.map { done.contains($0.id) ? Item(token:$0.token,version:"2",dependencies:$0.dependencies) : $0 }
    }
    func preview(_ update: Update, installed: [Item]) throws -> Plan {
        if manual == update.id { throw AdministratorRequired() }
        return Plan(root: update, dependencies: touch && !done.contains(f.id) && [a,b].contains(update.item) ? [Update(f,"2")] : [])
    }
    func apply(_ target: Update) throws {
        attempted.append(target.id)
        if cancelled == target.id {
            if partial { done.insert(f.id) }
            throw AuthorizationCancelled()
        }
        if timeout == target.id {
            if partial { done.insert(f.id) }
            throw SteinError("curl: (28) Homebrew operation timed out")
        }
        done.insert(target.id)
        if touch && [a,b].contains(target.item) { done.insert(f.id) }
    }
    func verify(_ change: Update, installed: [Item]) throws {
        guard done.contains(change.id) else { throw SteinError("verification") }
    }
}
@MainActor private final class Operator: Interaction {
    var busy: Set<String> = [a.id]
    var later = false
    var allowChanges = true
    var asked = 0
    var prompts = 0
    var exitResult = ExitOutcome.stopped
    var quitCalls = 0
    var extraResults: [String:ExitOutcome] = [:]
    var restored: [ReopenRequest] = []
    var latest = BatchResult()
    var atRestore: BatchResult?
    var warnings: [String:String] = [:]
    var uncertain = Set<String>()
    var approved = QuitApproval(owners:[])
    var ownersPerQuit = [Int]()
    var requiredAfterSkippingA: Set<String> = []
    var conflicts = [String:String]()
    var conflictAfter = 0
    var checks = 0
    func installationConflicts(in items: [Item]) async throws -> [String:String] {
        checks += 1
        return checks > conflictAfter ? conflicts : [:]
    }
    func running(in installed: [Item]) async throws -> Set<String> { busy }
    func allow(_ dependency: Update, for roots: [Update]) async -> Bool { asked += 1; return allowChanges }
    func choices(for items: [Item], needed: @escaping @MainActor (Set<String>) -> Set<String>) async -> [String : ExitChoice] {
        prompts += 1
        requiredAfterSkippingA = needed([a.id])
        return Dictionary(uniqueKeysWithValues: items.map {
            ($0.id, uncertain.contains($0.id) ? .keepSessions : (later ? .later : .quit(approved)))
        })
    }
    func quit(_ item: Item, approved: QuitApproval) async -> ExitOutcome {
        ownersPerQuit.append(approved.owners.count)
        quitCalls += 1
        let outcome = extraResults[item.id] ?? exitResult
        switch outcome {
        case .stopped, .closed: busy.remove(item.id)
        default: break
        }
        return outcome
    }
    func reopen(_ requests: [ReopenRequest]) async -> [String:String] {
        restored += requests
        atRestore = latest
        return warnings
    }
    func progress(_ state: BatchResult) { latest = state }
}

final class UpgradeTests: XCTestCase {
    private let batch = [a,b,e].map { Update($0,"2") }

    private var signedApp: ClosedApp {
        ClosedApp(path:"/Applications/A.app",identifier:"example.a",executable:"/Applications/A.app/Contents/MacOS/A",
                  build:"1",version:"1",team:nil,hash:Data([1]),signingID:"example.a",
                  signerSHA256:Data(repeating:7,count:32))
    }

    @MainActor func testReopenAfterAllWritesOnlyForOurConfirmedExits() async {
        let ui = Operator()
        ui.busy = [a.id,b.id]
        ui.extraResults[a.id] = .closed(signedApp)
        let outcome = await Upgrade(service:Store(),ui:ui).run(batch,monitored:monitor)
        XCTAssertEqual(ui.restored.map(\.item.id),[a.id])
        XCTAssertEqual(ui.restored.first?.upgraded,true)
        XCTAssertEqual(ui.atRestore?.ids(.verified),[a.id,b.id,e.id,f.id])
        XCTAssertEqual(ui.atRestore?.reopening,true)
        XCTAssertFalse(outcome.reopening)
    }

    @MainActor func testHandoffRestoresOnlyTheClosedAppsOnceAfterTheResultReturns() async throws {
        let ui = Operator()
        ui.busy = [a.id,b.id]
        ui.extraResults[a.id] = .closed(signedApp)
        let held = await Upgrade(service:Store(),ui:ui).run(batch,monitored:monitor,holdReopens:true)
        XCTAssertTrue(ui.restored.isEmpty)
        XCTAssertEqual(held.pendingReopens.map(\.item.id),[a.id])
        var returned = try JSONDecoder().decode(BatchResult.self,from:JSONEncoder().encode(held))
        XCTAssertEqual(returned.pendingReopens.first?.original.signerSHA256,signedApp.signerSHA256)
        await returned.restore(using:ui)
        XCTAssertTrue(returned.pendingReopens.isEmpty)
        await returned.restore(using:ui)
        XCTAssertEqual(ui.restored.map(\.item.id),[a.id])
        XCTAssertEqual(ui.restored.first?.upgraded,true)
    }

    @MainActor func testFailedDownloadRestoresOnlyOriginalAfterBandFAndNeverReplaysOnRetry() async {
        let ui = Operator()
        ui.exitResult = .closed(signedApp)
        let store = Store(timeout:a.id)
        let result = await Upgrade(service:store,ui:ui).run(batch,monitored:monitor)
        XCTAssertEqual(ui.restored.map(\.item.id),[a.id])
        XCTAssertEqual(ui.restored.first?.upgraded,false)
        XCTAssertEqual(ui.atRestore?.ids(.verified),[b.id,e.id,f.id])
        _ = await Upgrade(service:store,ui:ui,prior:result).run(result.failures,monitored:monitor)
        XCTAssertEqual(ui.restored.count,1)
    }

    @MainActor func testAnotherSessionAfterApprovalDefersAndRestoresAlreadyClosedConsumer() async {
        let ui = Operator()
        ui.busy = [a.id,b.id]
        ui.extraResults = [a.id:.closed(signedApp),b.id:.keepSessions]
        let result = await Upgrade(service:Store(),ui:ui).run(batch,monitored:monitor)
        XCTAssertEqual(result.ids(.verified),[e.id])
        XCTAssertEqual(result.ids(.deferred),[a.id,b.id])
        XCTAssertEqual(result.states[f.id],.protected)
        XCTAssertEqual(ui.restored.map(\.item.id),[a.id])
        XCTAssertEqual(ui.restored.first?.upgraded,false)
        XCTAssertNotNil(result.notices[b.id])
    }

    @MainActor func testMultipleOwnersMakeOneDecisionAndReopenOnceAfterSharedUpdate() async {
        let ui = Operator()
        let app = signedApp
        ui.approved = QuitApproval(owners:Set([Int32(11),22].map {
            AppInstance(pid:$0,started:Date(),path:app.path,identifier:app.identifier,executable:app.executable)
        }))
        ui.exitResult = .closed(app)
        let r = await Upgrade(service:Store(),ui:ui).run(batch,monitored:monitor)
        XCTAssertEqual(ui.ownersPerQuit,[2])
        XCTAssertEqual(ui.restored.map(\.item.id),[a.id])
        XCTAssertEqual(r.ids(.verified),monitor)
    }

    @MainActor func testResidualHelperBlocksSharedUpgradeAndReportsEveryName() async {
        let ui = Operator()
        let names = Set((0...9).map { "abc_helper_\($0).app (PID \(140 + $0))" })
        let message = ExitOutcome.remaining(names,timedOut:true,mainExited:true).message
        for name in names { XCTAssertTrue(message.contains(name)) }
        ui.exitResult = .residual(signedApp,message)
        let r = await Upgrade(service:Store(),ui:ui).run(batch,monitored:monitor)
        XCTAssertEqual(r.states[a.id],.failed(message))
        XCTAssertEqual(r.states[b.id],.deferred)
        XCTAssertEqual(r.states[f.id],.protected)
        XCTAssertEqual(r.ids(.verified),[e.id])
        XCTAssertEqual(ui.restored.map(\.item.id),[a.id])
        XCTAssertEqual(ui.restored.first?.upgraded,false)
    }

    @MainActor func testNoQuitForUncertainIdentityProtectsSharedDependencies() async {
        let ui = Operator()
        ui.uncertain = [a.id]
        let r = await Upgrade(service:Store(),ui:ui).run(batch,monitored:monitor)
        XCTAssertEqual(ui.quitCalls,0)
        XCTAssertEqual(r.ids(.deferred),[a.id,b.id])
        XCTAssertEqual(r.states[f.id],.protected)
        XCTAssertEqual(r.ids(.verified),[e.id])
        XCTAssertTrue(ui.restored.isEmpty)
        XCTAssertNotNil(r.notices[a.id])
    }

    @MainActor func testRelaunchWarningDoesNotRepeatSuccessfulUpdate() async {
        let ui = Operator()
        ui.exitResult = .closed(signedApp)
        ui.warnings[a.id] = "not verified"
        let result = await Upgrade(service:Store(),ui:ui).run(batch,monitored:monitor)
        XCTAssertEqual(result.notices[a.id],"not verified")
        XCTAssertTrue(result.failures.isEmpty)
        XCTAssertEqual(result.states[a.id],.verified)
    }

    @MainActor func testFailedQuitNeverLaunches() async {
        for action in [ExitOutcome.timedOut,.refused,.blocked("helper")] {
            let ui = Operator()
            ui.exitResult = action
            let r = await Upgrade(service:Store(),ui:ui).run(batch,monitored:monitor)
            XCTAssertEqual(r.failures,[batch[0]])
            XCTAssertTrue(ui.restored.isEmpty)
        }
    }

    @MainActor func testCancelAfterPartialDependencyUpgradeDefersOnlyTargetAndPreservesWarnings() async {
        let ui = Operator()
        ui.exitResult = .closed(signedApp)
        ui.warnings[a.id] = "could not reopen"
        let store = Store(partial:true,cancelled:a.id)
        let outcome = await Upgrade(service:store,ui:ui).run(batch,monitored:monitor)
        XCTAssertEqual(outcome.ids(.deferred),[a.id])
        XCTAssertEqual(outcome.ids(.verified),[b.id,e.id,f.id])
        XCTAssertTrue(outcome.failures.isEmpty)
        XCTAssertEqual(ui.restored.map(\.upgraded),[false])
        XCTAssertTrue(outcome.notices[a.id]?.contains("could not reopen") == true)
        XCTAssertTrue(outcome.notices[a.id]?.contains("Homebrew") == true)
        var settings = Preferences()
        settings.confirm(all,selection:monitor)
        let now = Date()
        outcome.saveDecisions(to:&settings,candidates:batch,now:now)
        XCTAssertEqual(settings.deadlines,[a.id:now.addingTimeInterval(86400)])
    }

    @MainActor func testSudoOnlyPlanKeepsItsAppOpenAndDoesNotOfferAutomaticRetry() async {
        let ui = Operator()
        let store = Store(manual:a.id)
        let outcome = await Upgrade(service:store,ui:ui).run(batch,monitored:monitor)
        XCTAssertEqual(outcome.states[a.id],.manual)
        XCTAssertTrue(outcome.needsAttention)
        XCTAssertTrue(outcome.failures.isEmpty)
        XCTAssertEqual(outcome.ids(.verified),[e.id])
        XCTAssertEqual(outcome.states[b.id],.deferred)
        XCTAssertEqual(outcome.states[f.id],.protected)
        XCTAssertEqual(ui.quitCalls,0)
        let attempts = await store.attempted
        XCTAssertEqual(attempts,[e.id])
    }

    @MainActor func testDuplicateInstallBlocksEvenClosedAppAndShowsBothLocations() async {
        let ui = Operator(), store = Store()
        ui.busy = []
        let detail = "/Applications/A.app\n/Users/example/Applications/A.app"
        ui.conflicts[a.id] = detail
        let result = await Upgrade(service:store,ui:ui).run(batch,monitored:monitor)
        XCTAssertEqual(result.states[a.id]?.failure,detail)
        XCTAssertEqual(result.ids(.verified),[b.id,e.id,f.id])
        let attempted = await store.attempted
        XCTAssertEqual(attempted,[b.id,e.id])
    }

    @MainActor func testDuplicateDetectedAfterSelectionProtectsRunningConsumer() async {
        let ui = Operator()
        ui.conflictAfter = 2
        ui.conflicts[a.id] = "two copies"
        let result = await Upgrade(service:Store(),ui:ui).run(batch,monitored:monitor)
        XCTAssertEqual(result.states[a.id],.failed("two copies"))
        XCTAssertEqual(ui.quitCalls,0)
        XCTAssertEqual(result.states[b.id],.deferred)
        XCTAssertEqual(result.states[f.id],.protected)
        XCTAssertEqual(result.ids(.verified),[e.id])
    }

    @MainActor func testDuplicateDependencyStopsItsConsumersOnly() async {
        let ui = Operator()
        ui.conflicts[f.id] = "duplicate dependency"
        let result = await Upgrade(service:Store(),ui:ui).run(batch,monitored:monitor)
        XCTAssertEqual(result.failures.map(\.id),[a.id,b.id])
        XCTAssertEqual(ui.quitCalls,0)
        XCTAssertEqual(result.ids(.verified),[e.id])
    }

    @MainActor func testRunningUncheckedAStopsBAndFButNotE() async {
        let ui = Operator(), store = Store()
        let r = await Upgrade(service:store,ui:ui).run(Array(batch.dropFirst()),monitored:monitor)
        XCTAssertEqual(ui.prompts,0)
        XCTAssertEqual(r.states[b.id],.deferred)
        XCTAssertEqual(r.states[f.id],.protected)
        XCTAssertEqual(r.states[e.id],.verified)
        let calls = await store.attempted
        XCTAssertEqual(calls,[e.id])
    }
    @MainActor func testLaterProtectsBAndF() async {
        let ui = Operator(), store = Store()
        ui.later = true
        let r = await Upgrade(service:store,ui:ui).run(batch,monitored:monitor)
        XCTAssertEqual(r.ids(.deferred),[a.id,b.id])
        XCTAssertEqual(r.states[f.id],.protected)
        XCTAssertEqual(ui.quitCalls,0)
        XCTAssertEqual(r.states[e.id],.verified)
    }
    @MainActor func testQuitTimeoutIsAFailureAndProtectsF() async {
        let ui = Operator(), store = Store()
        ui.exitResult = .timedOut
        let r = await Upgrade(service:store,ui:ui).run(batch,monitored:monitor)
        XCTAssertTrue(r.states[a.id]?.failure?.contains(tr(.exitTimeout(Policy.quitTimeoutText))) == true)
        XCTAssertEqual(r.failures,[batch[0]])
        XCTAssertEqual(r.states[b.id],.deferred)
        XCTAssertEqual(r.states[f.id],.protected)
        XCTAssertEqual(r.states[e.id],.verified)
        XCTAssertTrue(ui.busy.contains(a.id))
        let attempts = await store.attempted
        XCTAssertEqual(attempts,[e.id])
    }
    @MainActor func testClosedABrewTimeoutStillUpgradesBandF() async {
        let ui = Operator(), store = Store(timeout:a.id)
        let r = await Upgrade(service:store,ui:ui).run(batch,monitored:monitor)
        XCTAssertEqual(ui.quitCalls,1)
        XCTAssertEqual(ui.asked,0)
        XCTAssertEqual(r.failures,[batch[0]])
        XCTAssertTrue(r.states[a.id]?.failure?.contains("(28)") == true)
        XCTAssertEqual(r.ids(.verified),[b.id,f.id,e.id])
        let calls = await store.attempted
        XCTAssertEqual(calls,[a.id,b.id,e.id])
    }
    @MainActor func testClosedAFailsAfterFChanged() async {
        let ui = Operator(), store = Store(timeout:a.id,partial:true)
        let r = await Upgrade(service:store,ui:ui).run(batch,monitored:monitor)
        XCTAssertEqual(r.failures,[batch[0]])
        XCTAssertEqual(r.ids(.verified),[b.id,e.id,f.id])
        let attempts = await store.attempted
        XCTAssertEqual(attempts,[a.id,b.id,e.id])
    }
    @MainActor func testWithdrawingQuitForAAlsoWithdrawsBOnly() async {
        let ui = Operator()
        ui.busy = [a.id,b.id,e.id]
        _ = await Upgrade(service:Store(),ui:ui).run(batch,monitored:monitor)
        XCTAssertEqual(ui.requiredAfterSkippingA,[e.id])
    }
    @MainActor func testRetryPreservesBDeadline() async {
        let ui = Operator()
        ui.exitResult = .timedOut
        let r = await Upgrade(service:Store(),ui:ui).run(batch,monitored:monitor)
        var settings = Preferences()
        settings.confirm(all,selection:monitor)
        let now = Date(timeIntervalSince1970:4)
        r.saveDecisions(to:&settings,candidates:batch,now:now)
        var retry = r
        retry.record(batch[0],.verified)
        retry.saveDecisions(to:&settings,candidates:batch,previous:r,now:now.addingTimeInterval(1728))
        XCTAssertEqual(settings.deadlines,[b.id:now.addingTimeInterval(86400)])
    }
    @MainActor func testRetryRevalidatesInstalledTargetsWithoutASecondUpgrade() async {
        let ui = Operator(), store = Store()
        ui.busy.removeAll()
        var prior = BatchResult()
        prior.authorizedRoots = [a.id]
        prior.record(batch[0], .failed("verification interrupted"))
        prior.record(Update(f,"2"), .failed("verification interrupted"))
        await store.markInstalled([a.id,f.id])
        let r = await Upgrade(service:store,ui:ui,prior:prior).run(prior.failures,monitored:[a.id])
        let calls = await store.attempted
        XCTAssertTrue(calls.isEmpty)
        XCTAssertEqual(r.ids(.verified),[a.id,f.id])
    }
    @MainActor func testRetryNeverPromotesADependencyToAStandaloneTarget() async {
        let ui = Operator(), store = Store()
        ui.busy.removeAll()
        var prior = BatchResult()
        prior.authorizedRoots = [a.id]
        prior.record(Update(f,"2"), .failed("verification interrupted"))
        let r = await Upgrade(service:store,ui:ui,prior:prior).run(prior.failures,monitored:[a.id,f.id])
        let calls = await store.attempted
        XCTAssertTrue(calls.isEmpty)
        XCTAssertEqual(r.failures.map(\.id),[f.id])
    }
    @MainActor func testNoFChangeAllowsB() async {
        let ui = Operator()
        let r = await Upgrade(service:Store(touch:false),ui:ui).run(Array(batch.dropFirst()),monitored:monitor)
        XCTAssertEqual(r.ids(.verified),[b.id,e.id])
    }
    @MainActor func testConsentOnceForSharedDependency() async {
        let ui = Operator()
        let r = await Upgrade(service:Store(),ui:ui).run(batch,monitored:monitor.subtracting([f.id]))
        XCTAssertEqual(ui.asked,1)
        XCTAssertEqual(r.ids(.verified),monitor)
    }
    @MainActor func testDeclineIsNextVersionOnly() async {
        let ui = Operator()
        ui.allowChanges = false
        let monitored = monitor.subtracting([f.id])
        let r = await Upgrade(service:Store(),ui:ui).run(batch,monitored:monitored)
        XCTAssertEqual(ui.asked,1)
        XCTAssertEqual(ui.quitCalls,0)
        XCTAssertEqual(r.ids(.nextVersion),[a.id,b.id])
        XCTAssertEqual(r.states[e.id],.verified)
        var settings = Preferences()
        settings.confirm(all,selection:monitored)
        r.saveDecisions(to:&settings,candidates:batch)
        XCTAssertFalse(settings.monitored!.contains(f.id))
        XCTAssertTrue(settings.visible(Array(batch.prefix(2)),manual:false,now:.distantFuture).isEmpty)
        XCTAssertEqual(settings.visible([Update(a,"3"),batch[1]],manual:false).count,2)
    }
    func testTransitiveClosureHandlesCycle() {
        let x = Item(token:"x",version:"1",dependencies:["formula:y"])
        let y = Item(token:"y",version:"1",dependencies:["formula:x","formula:f"])
        XCTAssertEqual(DependencyGraph([x,y,f,e]).protected(by:[x.id]),[x.id,y.id,f.id])
    }
    func testHomebrew7PlansAndUnexpectedChanges() throws {
        let output = """
        ==> Would install 1 dependency:
        newlib   3.1
        ==> Would upgrade 1 dependency:
        f     1  -> 2
        ==> Would upgrade 1 requested outdated package
        a     1 -> 2 (27MB)
        """
        let p = try Preview.parse(output,root:batch[0],installed:all)
        XCTAssertEqual(p.dependencies.map(\.item.token),["newlib","f"])
        XCTAssertThrowsError(try Preview.parse(output.replacingOccurrences(of:"1 dependency:",with:"2 dependencies:"),root:batch[0],installed:all))
        XCTAssertThrowsError(try Preview.parse(output,root:Update(a,"3"),installed:all))
    }
    func testActualBrewReadAndPreview() async throws {
        guard ProcessInfo.processInfo.environment["STEIN_LOCAL_CHECK"] == "1" else { throw XCTSkip("Opt-in smoke test") }
        let inventory = try Inventory.locate()
        let items = try await inventory.read()
        let sampled = items.filter { ["awscli","tendedero","xnviewmp","gcloud-cli"].contains($0.token) }
        let brew = Homebrew(inventory:inventory)
        let scan = try await brew.check(sampled, refresh:false)
        XCTAssertTrue(scan.issues.isEmpty, scan.issues.joined())
        XCTAssertEqual(scan.checked.count,sampled.count)
        for candidate in scan.updates {
            let plan = try await brew.preview(candidate,installed:items)
            print("Read-only preview",candidate.item.name,plan.dependencies.count)
        }
    }
}
