import XCTest
@testable import Daqqa

final class OrderPayloadTests: XCTestCase {
    func testLegacyPushContentStateStillDecodes() throws {
        let json = #"{"status":"ready","updatedAt":1796083200,"version":3}"#.data(using: .utf8)!
        let state = try JSONDecoder().decode(OrderAttributes.ContentState.self, from: json)
        XCTAssertTrue(state.isReady)
        XCTAssertFalse(state.isEnded)
        XCTAssertEqual(state.version, 3)
        XCTAssertEqual(state.startedAt, 1796083200)
        XCTAssertNil(state.endedAt)
    }

    func testTerminalClockFreezesAtServerHandoffTime() {
        let state = OrderAttributes.ContentState(
            status: "collected",
            updatedAt: 1_800_000_100,
            version: 4,
            notificationLocale: "ar",
            startedAt: 1_800_000_000,
            endedAt: 1_800_000_075
        )
        XCTAssertTrue(state.isEnded)
        XCTAssertEqual(state.endedAtDate, Date(timeIntervalSince1970: 1_800_000_075))
        XCTAssertEqual(state.currentStep, 2)
    }

    func testOlderActivityAttributesDecodeWithoutNewOrderLinkFields() throws {
        let json = #"{"orderID":"order-1","number":47,"cafeName":"Dose Cafe","shirtText":"DAQQA","brandPrimary":"#B94733"}"#.data(using: .utf8)!
        let attributes = try JSONDecoder().decode(OrderAttributes.self, from: json)
        XCTAssertEqual(attributes.orderID, "order-1")
        XCTAssertEqual(attributes.number, 47)
        XCTAssertEqual(attributes.orderToken, "")
        XCTAssertEqual(attributes.orderURL, "")
    }

    func testTerminalStates() {
        for status in ["collected", "cancelled", "expired"] {
            XCTAssertTrue(OrderAttributes.ContentState(status: status, updatedAt: 0, version: 4).isEnded)
        }
    }
}
