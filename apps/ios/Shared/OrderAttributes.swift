import ActivityKit
import Foundation
struct OrderAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        let status: String
        let updatedAt: Int
        let version: Int
        let notificationLocale: String?
        init(status: String, updatedAt: Int, version: Int, notificationLocale: String? = nil) {
            self.status = status
            self.updatedAt = updatedAt
            self.version = version
            self.notificationLocale = notificationLocale
        }
        var isReady: Bool { status == "ready" }
        var isEnded: Bool { ["collected", "cancelled", "expired"].contains(status) }
        var label: String {
            switch status {
            case "ready": return localized("جاهز للاستلام", "Ready for pickup", "Teslim almaya hazır")
            case "collected": return localized("تم التسليم", "Collected", "Teslim edildi")
            case "cancelled": return localized("تم الإلغاء", "Cancelled", "İptal edildi")
            case "expired": return localized("انتهى الطلب", "Expired", "Süresi doldu")
            case "created": return localized("تم استلام طلبك", "Order received", "Sipariş alındı")
            default: return localized("نحضّر طلبك", "Preparing your order", "Siparişiniz hazırlanıyor")
            }
        }
        private func localized(_ arabic: String, _ english: String, _ turkish: String) -> String {
            switch notificationLocale ?? "" {
            case "ar": return arabic
            case "tr": return turkish
            case "en": return english
            default: return NSLocalizedString(english, comment: "")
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
    let notification_locale: String?
    let shirt_text: String
    let brand_primary: String
    var state: OrderAttributes.ContentState { .init(status: status, updatedAt: Int(Date().timeIntervalSince1970), version: version, notificationLocale: notification_locale ?? "ar") }
}
