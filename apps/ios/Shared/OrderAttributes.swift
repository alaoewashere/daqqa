import ActivityKit
import Foundation

struct OrderAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        let status: String
        let updatedAt: Int
        let version: Int
        let notificationLocale: String?
        let startedAt: Int
        let endedAt: Int?

        init(
            status: String,
            updatedAt: Int,
            version: Int,
            notificationLocale: String? = nil,
            startedAt: Int? = nil,
            endedAt: Int? = nil
        ) {
            self.status = status
            self.updatedAt = updatedAt
            self.version = version
            self.notificationLocale = notificationLocale
            self.startedAt = startedAt ?? updatedAt
            self.endedAt = endedAt
        }

        var isReady: Bool { status == "ready" }
        var isEnded: Bool { ["collected", "cancelled", "expired"].contains(status) }
        var currentStep: Int {
            switch status {
            case "ready": return 1
            case "collected": return 2
            default: return 0
            }
        }
        var startedAtDate: Date { Date(timeIntervalSince1970: TimeInterval(startedAt)) }
        var endedAtDate: Date? {
            guard let endedAt else { return nil }
            return max(startedAtDate, Date(timeIntervalSince1970: TimeInterval(endedAt)))
        }
        var usesRightToLeftLayout: Bool { notificationLocale == "ar" }

        var label: String {
            switch status {
            case "ready": return localized("جاهز للاستلام", "Ready for pickup", "Teslim almaya hazır")
            case "collected": return localized("تم التسليم", "Delivered", "Teslim edildi")
            case "cancelled": return localized("تم الإلغاء", "Cancelled", "İptal edildi")
            case "expired": return localized("انتهى الطلب", "Expired", "Süresi doldu")
            case "created": return localized("تم استلام طلبك", "Order received", "Sipariş alındı")
            default: return localized("نحضّر طلبك", "Preparing your order", "Siparişiniz hazırlanıyor")
            }
        }

        var preparingLabel: String {
            localized("قيد التحضير", "Preparing", "Hazırlanıyor")
        }
        var readyLabel: String {
            localized("جاهز للاستلام", "Ready for pickup", "Teslim almaya hazır")
        }
        var deliveredLabel: String {
            localized("تم التسليم", "Delivered", "Teslim edildi")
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
    let orderToken: String
    let orderURL: String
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
    let ended_at: String?

    var endedDate: Date? { Self.parseServerDate(ended_at) }

    func contentState(trackingStartedAt: Date) -> OrderAttributes.ContentState {
        let finalDate = isTerminal ? endedDate : nil
        return .init(
            status: status,
            updatedAt: Int(Date().timeIntervalSince1970),
            version: version,
            notificationLocale: notification_locale ?? "ar",
            startedAt: Int(trackingStartedAt.timeIntervalSince1970),
            endedAt: finalDate.map { Int($0.timeIntervalSince1970) }
        )
    }

    private var isTerminal: Bool {
        ["collected", "cancelled", "expired"].contains(status)
    }

    private static func parseServerDate(_ value: String?) -> Date? {
        guard let value else { return nil }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractional.date(from: value) { return date }
        let standard = ISO8601DateFormatter()
        standard.formatOptions = [.withInternetDateTime]
        return standard.date(from: value)
    }
}
