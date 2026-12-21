import XCTest
@testable import SteinCore

final class ProductTests: XCTestCase {
    private let main = Item(kind:.cask,token:"stein",tap:SteinComponent.tap,version:"0.5.0")
    private let helper = Item(kind:.cask,token:"stein-updater",tap:SteinComponent.tap,version:"0.5.0")
    private let other = Item(token:"tool",version:"1")
    private var pair: [Update] { [Update(main,"0.5.1"),Update(helper,"0.5.1")] }

    func testOneChoiceEvenForHelperOnly() throws {
        for updates in [pair, [pair[1]], [pair[0]]] {
            let rows = ProductRow.rows([helper,main,other],updates:updates)
            XCTAssertEqual(rows.count,1)
            let row = try XCTUnwrap(rows.first)
            XCTAssertEqual(row.id,main.id)
            XCTAssertEqual(row.updater,helper)
            XCTAssertEqual(row.updaterLatest,updates.first { $0.item == helper }?.target)
            XCTAssertEqual(row.latest,updates.first { $0.item == main }?.target)
        }
        var settings = Preferences()
        settings.confirm([main],selection:[main.id])
        XCTAssertTrue(settings.newItems(in:[main,helper]).isEmpty)
        settings.reconcile([main,helper])
        XCTAssertEqual(settings.visible(pair,manual:true),pair)
        settings.confirm([main,helper],selection:[])
        XCTAssertFalse(settings.enabled)
        XCTAssertTrue(settings.visible(pair,manual:true).isEmpty)
    }

    func testExactTapAndKindRequired() {
        let same = Item(kind:.cask,token:"stein-updater",tap:"another/tap",version:"1")
        let cli = Item(token:"stein",tap:SteinComponent.tap,version:"1")
        XCTAssertNil(same.component)
        XCTAssertEqual(same.id,same.productID)
        XCTAssertNil(cli.component)
        XCTAssertEqual(SteinComponent.rows([same,main,helper,cli]),[same,main,cli])
        XCTAssertFalse(same.reservedForHandoff)
        XCTAssertTrue(Item(kind:.cask,token:"alias",version:"1",paths:["/Applications/Stein.app"]).reservedForHandoff)
    }

    func testSafeUpgradeOrderAndConsistentTargets() throws {
        let regular = Update(other,"2")
        XCTAssertEqual(SteinComponent.order(pair + [regular]),[regular,pair[1],pair[0]])
        try SteinComponent.paired(pair)
        XCTAssertThrowsError(try SteinComponent.paired([pair[0],pair[0]]))
        try SteinComponent.paired([pair[0],Update(helper,"0.5.2")])
        try SteinComponent.paired([pair[0]])
        try SteinComponent.paired([pair[1]])
        XCTAssertThrowsError(try SteinComponent.paired([]))
        for target in ["0.5.0", "0.4.9", "0.6", "0.5.1-beta", "0.5.01", "0.6.0\n"] {
            XCTAssertThrowsError(try SteinComponent.paired([pair[0],Update(helper,target)]))
        }
        let row = try XCTUnwrap(ProductRow.rows([main,helper],updates:[pair[0], Update(helper,"0.6.2")]).first)
        XCTAssertEqual(row.latest,"0.5.1")
        XCTAssertEqual(row.updaterLatest,"0.6.2")
        XCTAssertThrowsError(try SteinComponent.paired([regular]))
        let pin = Item(kind:.cask,token:"stein-updater",tap:SteinComponent.tap,version:"0.5.0",pinned:true)
        XCTAssertThrowsError(try SteinComponent.paired([pair[0],Update(pin,"0.5.1")]))
    }

    func testSingleReminderKeepsBothBaselinesAndPartialFailure() throws {
        var p = Preferences()
        p.confirm([main,helper],selection:[main.id])
        p.deferUpdates([helper.id],until:.version,candidates:pair)
        p.groupComponents()
        XCTAssertEqual(p.baseline.count,2)
        XCTAssertTrue(p.visible(pair,manual:false).isEmpty)
        let changed = [pair[0],Update(helper,"0.5.2")]
        XCTAssertEqual(p.visible(changed,manual:false),changed)
        p.removeResolved(checked:[main.id],outstanding:[])
        XCTAssertEqual(p.waitingForVersion,[main.id])
        var batch = BatchResult()
        batch.record(pair[1],.verified)
        batch.record(pair[0],.failed("retry main"))
        let roundTrip = try JSONDecoder().decode(BatchResult.self,from:JSONEncoder().encode(batch))
        XCTAssertEqual(roundTrip.failures,[pair[0]])
        roundTrip.saveDecisions(to:&p,candidates:pair)
        XCTAssertEqual(p.waitingForVersion,[main.id])
        p.removeResolved(checked:[main.id,helper.id],outstanding:[])
        XCTAssertTrue(p.waitingForVersion.isEmpty)
        p.deferUpdates([helper.id],until:.day,candidates:pair)
        XCTAssertTrue(p.visible(pair,manual:false).isEmpty)
        XCTAssertEqual(p.visible(pair,manual:true),pair)
    }
}
