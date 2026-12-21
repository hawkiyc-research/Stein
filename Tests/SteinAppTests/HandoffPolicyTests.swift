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
}
