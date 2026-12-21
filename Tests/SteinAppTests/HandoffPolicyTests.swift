import SteinLocalization
import SteinCore
import XCTest
@testable import SteinBridge

final class HandoffPolicyTests: XCTestCase {
    func testSignedProtocolAndCertificateBothRequired() {
        let pin = String(repeating:"a",count:64)
        let other = String(repeating:"b",count:64)
        func valid(_ protocols: [Any], _ certificate: String, metadataPin: String? = nil) -> Bool {
            HandoffPolicy.accepts(pin:pin,fingerprint:certificate,metadata:[
                "SteinHandoffProtocols":protocols, "SteinSignerSHA256":metadataPin ?? pin])
        }
        XCTAssertTrue(valid([1,2],pin))
        XCTAssertFalse(valid([2],pin))
        XCTAssertFalse(valid([],pin))
        XCTAssertFalse(valid([true],pin))
        XCTAssertFalse(valid([1],other))
        XCTAssertFalse(valid([1],other,metadataPin:other))
        XCTAssertFalse(valid([1],pin,metadataPin:other))
        XCTAssertFalse(HandoffPolicy.accepts(pin:"",fingerprint:"",metadata:[:]))
    }

    func testLanguageRoundTripsWithIndependentProtocolOneVersions() throws {
        struct LegacyTransfer: Decodable { let chinese: Bool }
        let original = Language.current
        defer { original.apply() }
        let change = Update(Item(kind: .cask, token: "stein", version: "0.5.0"), "0.6.0")
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        for language in Language.allCases where language != .system {
            language.apply()
            let data = try encoder.encode(Transfer(batch: BatchResult(), candidates: [change], change: change))
            XCTAssertEqual(try decoder.decode(Transfer.self, from: data).language, language)
            let legacy = try decoder.decode(LegacyTransfer.self, from: data)
            XCTAssertEqual(legacy.chinese, language == .traditionalChinese)
            var old = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
            old.removeValue(forKey: "languageCode")
            let fromOldApp = try decoder.decode(Transfer.self, from: JSONSerialization.data(withJSONObject: old))
            XCTAssertEqual(fromOldApp.language, legacy.chinese ? .traditionalChinese : .english)
        }
    }
}
