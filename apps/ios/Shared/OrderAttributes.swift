import ActivityKit
import Foundation
struct OrderAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        let status: String
        let updatedAt: Int
        let version: Int
        var isReady: Bool { status == "ready" }
        var isEnded: Bool { ["collected", "cancelled", "expired"].contains(status) }
        var label: String {
            switch status {
            case "ready": return String(localized: "Ready for pickup")
            case "collected": return String(localized: "Collected")
            case "cancelled": return String(localized: "Cancelled")
            case "expired": return String(localized: "Expired")
            case "created": return String(localized: "Order received")
            default: return String(localized: "Preparing your order")
            }
        }
    }
    let orderID: String
    let number: Int
    let cafeName: String
    let shirtText: String
    let brandPrimary: String
}
struct CustomerOrder: Decodable {
    let id: String
    let number: Int
    let status: String
    let version: Int
    let cafe_name: String
    let cafe_name_ar: String
    let shirt_text: String
    let brand_primary: String
    var state: OrderAttributes.ContentState { .init(status: status, updatedAt: Int(Date().timeIntervalSince1970), version: version) }
}
