import SwiftUI
import ActivityKit
@MainActor final class OrderSession: ObservableObject {
    @Published var order: CustomerOrder?
    @Published var error: String?
    @Published var tracking = false
    private var activity: Activity<OrderAttributes>?
    private var tokenTask: Task<Void, Never>?
    private var pollTask: Task<Void, Never>?
    private var orderToken: String?
    private var deviceID = UUID().uuidString
    private var baseURL: URL { URL(string: Bundle.main.object(forInfoDictionaryKey: "DaqqaOrigin") as? String ?? "https://example.invalid")! }
    func open(_ url: URL) async {
        guard url.scheme == "https", url.host == baseURL.host, url.pathComponents.count == 3,
              url.pathComponents[1] == "o", url.lastPathComponent.range(of: "^[a-f0-9]{64}$", options: .regularExpression) != nil else {
            error = String(localized: "Scan a valid Daqqa order QR code."); return
        }
        tokenTask?.cancel(); pollTask?.cancel();
        if orderToken != url.lastPathComponent { order = nil; activity = nil; deviceID = UUID().uuidString }
        orderToken = url.lastPathComponent
        await refresh()
        guard let order, !order.state.isEnded else { return }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            error = String(localized: "Live Activities are disabled. Follow your order here."); return
        }
        do {
            // https://developer.apple.com/documentation/appclip/offering-live-activities-with-your-app-clip
            activity = Activity<OrderAttributes>.activities.first(where: { $0.attributes.orderID == order.id })
            if activity == nil {
                activity = try Activity.request(attributes: OrderAttributes(orderID: order.id, number: order.number, cafeName: Locale.current.language.languageCode?.identifier == "ar" ? order.cafe_name_ar : order.cafe_name, shirtText: order.shirt_text, brandPrimary: order.brand_primary), content: .init(state: order.state, staleDate: Date().addingTimeInterval(900)), pushType: .token)
            }
            guard let activity else { return }
            tokenTask = Task { [weak self] in
                for await token in activity.pushTokenUpdates {
                    guard !Task.isCancelled else { return }
                    await self?.register(token)
                }
            }
            if let token = activity.pushToken { await register(token) }
            pollTask = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 3_000_000_000)
                    guard !Task.isCancelled else { return }
                    await self?.refresh()
                }
            }
        } catch { self.error = String(localized: "Could not start the lock screen card. Keep this page open.") }
    }
    private func refresh() async {
        guard let orderToken else { return }
        do {
            var request = URLRequest(url: baseURL.appendingPathComponent("api/o/\(orderToken)")); request.cachePolicy = .reloadIgnoringLocalCacheData
            let (data,response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { throw URLError(.badServerResponse) }
            let fresh = try JSONDecoder().decode(CustomerOrder.self, from: data)
            guard fresh.version >= (order?.version ?? 0) else { return }
            order = fresh
            if let activity {
                if fresh.state.isEnded {
                    await activity.end(.init(state: fresh.state, staleDate: nil), dismissalPolicy: .immediate)
                    pollTask?.cancel(); tracking = false
                } else if fresh.version > activity.content.state.version {
                    await activity.update(.init(state: fresh.state, staleDate: Date().addingTimeInterval(900)))
                }
            }
        } catch { self.error = String(localized: "Connection interrupted. Please check the pickup display.") }
    }
    private func register(_ token: Data) async {
        guard let orderToken else { return }
        #if APPCLIP
        let target = "clip"
        #else
        let target = "app"
        #endif
        let preferredLocale = Locale.current.language.languageCode?.identifier ?? "en"
        let deviceLocale = ["ar", "tr"].contains(preferredLocale) ? preferredLocale : "en"
        let body: [String:String] = ["platform":"ios_live_activity", "deviceId":deviceID, "locale":deviceLocale, "token":token.map { String(format: "%02x", $0) }.joined(), "target":target]
        for attempt in 0..<5 {
            if Task.isCancelled { return }
            do {
                var request = URLRequest(url: baseURL.appendingPathComponent("api/o/\(orderToken)/subscribe")); request.httpMethod="POST"; request.setValue("application/json",forHTTPHeaderField:"Content-Type"); request.httpBody=try JSONSerialization.data(withJSONObject:body)
                let (_, response) = try await URLSession.shared.data(for:request)
                guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
                tracking=true; error=nil; return
            } catch { try? await Task.sleep(nanoseconds: UInt64(1 << attempt) * 1_000_000_000) }
        }
        error=String(localized:"Background alerts could not connect. Keep this view open or check the pickup display.")
    }
}
