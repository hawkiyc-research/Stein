import XCTest
@testable import SteinCore

final class ModelTests: XCTestCase {
    let a = Item(token: "alpha", version: "1")
    let b = Item(token: "beta", version: "1")
    let c = Item(token: "charlie", version: "1")
    let d = Item(token: "delta", version: "1")

    func testPausedAndCancelledSetupAreDistinctAcrossLaunch() throws {
        let file = PreferenceFile(url: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        var state = try file.load()
        XCTAssertFalse(state.configured)
        state.confirm([a, b], selection: [])
        try file.save(state)
        let read = try file.load()
        XCTAssertTrue(read.configured)
        XCTAssertFalse(read.enabled)
        XCTAssertTrue(read.newItems(in: [a, b, d]).isEmpty)
    }
    func testInventoryDiffAndPersistentDecisions() {
        var state = Preferences()
        state.confirm([a, b], selection: [a.id])
        XCTAssertEqual(state.newItems(in: [a, c]), [c])
        state.record(c, monitor: false)
        state.record(d, monitor: true)
        state.reconcile([a, c, d])
        XCTAssertTrue(state.newItems(in: [a, c, d]).isEmpty)
        XCTAssertEqual(state.monitored, [a.id, d.id])
        XCTAssertEqual(state.newItems(in: [Item(token: "alpha", version: "2")]), [])
        XCTAssertEqual(state.newItems(in: [Item(kind: .cask, token: "alpha", version: "2")]).count, 1)
    }
    func testNextVersionIncludesEveryoneAndNewD() {
        var p = Preferences()
        p.confirm([a,b,c], selection: [a.id,b.id,c.id])
        let batch = [Update(a,"0.0.3"),Update(b,"1.0.3"),Update(c,"2.5")]
        p.deferUpdates(Set(batch.map(\.id)), until: .version, candidates: batch)
        XCTAssertTrue(p.visible(batch.reversed(), manual: false).isEmpty)
        XCTAssertEqual(p.visible(batch, manual: true), batch)
        XCTAssertTrue(p.visible(Array(batch.dropLast()), manual: false).isEmpty)
        XCTAssertTrue(p.visible(batch + [Update(d,"3")], manual: false).isEmpty)
        XCTAssertEqual(p.visible([Update(a,"0.0.4")] + batch.dropFirst(), manual: false).count, 3)
        p.record(d, monitor: true)
        XCTAssertEqual(p.visible(batch + [Update(d,"3")], manual: false).count, 4)
    }
    func testTimeAcrossWakeAndRestart() throws {
        var p = Preferences()
        let date = Date(timeIntervalSince1970: 1000)
        p.confirm([a,b], selection: [a.id,b.id])
        let batch = [Update(a,"2"), Update(b,"2")]
        p.deferUpdates([b.id], until: .day, candidates: batch, now: date)
        p = try JSONDecoder().decode(Preferences.self, from: JSONEncoder().encode(p))
        XCTAssertEqual(p.visible(batch, manual:false, now:date.addingTimeInterval(86399)), [batch[0]])
        XCTAssertEqual(p.visible(batch, manual:false, now:date.addingTimeInterval(86400)), batch)
        p.confirm([a,b], selection: [a.id])
        XCTAssertNil(p.nextDeadline)
    }
    func testTonightAndLocales() {
        var zone = Calendar(identifier: .gregorian)
        zone.timeZone = TimeZone(identifier: "Asia/Taipei")!
        let start = zone.date(from: DateComponents(year: 2026,month: 12, day: 18,hour: 19, minute: 59))!
        XCTAssertEqual(Reminder.tonight.deadline(at: start,calendar: zone),start.addingTimeInterval(60))
        XCTAssertNil(Reminder.tonight.deadline(at: start.addingTimeInterval(60),calendar: zone))
        XCTAssertEqual(Reminder.hour.deadline(at: start),start.addingTimeInterval(3600))
        XCTAssertTrue(Language.chinese("zh-Hant-TW"))
        XCTAssertTrue(Language.chinese("zh_CN"))
        XCTAssertFalse(Language.chinese("ja-JP"))
    }
    func testLocalInventoryReadOnly() async throws {
        guard ProcessInfo.processInfo.environment["STEIN_LOCAL_CHECK"] == "1" else { throw XCTSkip("Local Homebrew inventory is opt-in") }
        let inventory = try Inventory.locate()
        let list = try await inventory.read()
        XCTAssertEqual(Set(list.map(\.id)).count, list.count)
        for k in Kind.allCases {
            print(k.rawValue, list.filter { $0.kind == k }.count)
        }
        print("Readers", WorkBudget.limit(brew: false), "CLI", WorkBudget.limit(brew: true))
        if let cli = list.first(where: { $0.token == "awscli" }) { XCTAssertFalse(cli.dependencies.isEmpty) }
    }
}
