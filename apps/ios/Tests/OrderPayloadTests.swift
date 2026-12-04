import XCTest
@testable import Daqqa
final class OrderPayloadTests: XCTestCase {
    func testPushContentStateContract() throws {
        let json = #"{"status":"ready","updatedAt":1796083200,"version":3}"#.data(using:.utf8)!
        let state = try JSONDecoder().decode(OrderAttributes.ContentState.self,from:json)
        XCTAssertTrue(state.isReady)
        XCTAssertFalse(state.isEnded)
        XCTAssertEqual(state.version,3)
    }
    func testTerminalStates() {
        for status in ["collected","cancelled","expired"] {
            XCTAssertTrue(OrderAttributes.ContentState(status:status,updatedAt:0,version:4).isEnded)
        }
    }
}
