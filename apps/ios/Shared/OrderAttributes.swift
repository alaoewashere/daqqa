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

        private enum CodingKeys: String, CodingKey {
            case status, updatedAt, version, notificationLocale, startedAt, endedAt
        }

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

        init(from decoder: Decoder) throws {
            let values = try decoder.container(keyedBy: CodingKeys.self)
            status = try values.decode(String.self, forKey: .status)
            updatedAt = try values.decode(Int.self, forKey: .updatedAt)
            version = try values.decode(Int.self, forKey: .version)
            notificationLocale = try values.decodeIfPresent(String.self, forKey: .notificationLocale)
            startedAt = try values.decodeIfPresent(Int.self, forKey: .startedAt) ?? updatedAt
            endedAt = try values.decodeIfPresent(Int.self, forKey: .endedAt)
        }

        func encode(to encoder: Encoder) throws {
            var values = encoder.container(keyedBy: CodingKeys.self)
            try values.encode(status, forKey: .status)
            try values.encode(updatedAt, forKey: .updatedAt)
            try values.encode(version, forKey: .version)
            try values.encodeIfPresent(notificationLocale, forKey: .notificationLocale)
            try values.encode(startedAt, forKey: .startedAt)
            try values.encodeIfPresent(endedAt, forKey: .endedAt)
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

        var preparingLabel: String { localized("قيد التحضير", "Preparing", "Hazırlanıyor") }
        var readyLabel: String { localized("جاهز للاستلام", "Ready for pickup", "Teslim almaya hazır") }
        var deliveredLabel: String { localized("تم التسليم", "Delivered", "Teslim edildi") }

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

    private enum CodingKeys: String, CodingKey {
        case orderID, orderToken, orderURL, number, cafeName, shirtText, brandPrimary
    }

    init(orderID: String, orderToken: String, orderURL: String, number: Int, cafeName: String, shirtText: String, brandPrimary: String) {
        self.orderID = orderID
        self.orderToken = orderToken
        self.orderURL = orderURL
        self.number = number
        self.cafeName = cafeName
        self.shirtText = shirtText
        self.brandPrimary = brandPrimary
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        orderID = try values.decode(String.self, forKey: .orderID)
        orderToken = try values.decodeIfPresent(String.self, forKey: .orderToken) ?? ""
        orderURL = try values.decodeIfPresent(String.self, forKey: .orderURL) ?? ""
        number = try values.decode(Int.self, forKey: .number)
        cafeName = try values.decode(String.self, forKey: .cafeName)
        shirtText = try values.decode(String.self, forKey: .shirtText)
        brandPrimary = try values.decode(String.self, forKey: .brandPrimary)
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(orderID, forKey: .orderID)
        try values.encode(orderToken, forKey: .orderToken)
        try values.encode(orderURL, forKey: .orderURL)
        try values.encode(number, forKey: .number)
        try values.encode(cafeName, forKey: .cafeName)
        try values.encode(shirtText, forKey: .shirtText)
        try values.encode(brandPrimary, forKey: .brandPrimary)
    }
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
    let created_at: String?
    let preparing_at: String?
    let ready_at: String?
    let collected_at: String?
    let ended_at: String?

    // Keep the order-view label API while the Live Activity uses the full timestamped state.
    var state: OrderAttributes.ContentState {
        contentState(trackingStartedAt: Self.parseServerDate(created_at) ?? Date())
    }

    var endedDate: Date? { Self.parseServerDate(ended_at) ?? Self.parseServerDate(collected_at) }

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

    var isTerminal: Bool {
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
