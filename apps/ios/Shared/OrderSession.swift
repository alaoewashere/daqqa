import SwiftUI
import ActivityKit

@MainActor
final class OrderSession: ObservableObject {
    @Published var order: CustomerOrder?
    @Published var error: String?
    @Published var tracking = false

    private var activity: Activity<OrderAttributes>?
    private var tokenTasks: [String: Task<Void, Never>] = [:]
    private var pollTask: Task<Void, Never>?
    private var orderToken: String?
    private var trackingStartedAt: Date?

    private var baseURL: URL {
        URL(string: Bundle.main.object(forInfoDictionaryKey: "DaqqaOrigin") as? String ?? "https://example.invalid")!
    }

    func open(_ url: URL) async {
        guard url.scheme == "https",
              url.host == baseURL.host,
              url.pathComponents.count == 3,
              url.pathComponents[1] == "o",
              url.lastPathComponent.range(of: "^[a-f0-9]{64}$", options: .regularExpression) != nil else {
            error = String(localized: "Scan a valid Daqqa order QR code.")
            return
        }

        let scannedToken = url.lastPathComponent
        pollTask?.cancel()
        tracking = false

        if orderToken != scannedToken {
            order = nil
            activity = nil
            trackingStartedAt = nil
        }
        orderToken = scannedToken
        error = nil

        // Validate the QR capability and current status before creating or reusing an activity.
        await refresh()
        guard let order, !order.isTerminal else { return }

        let matchingActivity = Activity<OrderAttributes>.activities.first {
            $0.attributes.orderID == order.id &&
            ($0.attributes.orderToken == scannedToken || $0.attributes.orderToken.isEmpty) &&
            $0.activityState != .ended &&
            $0.activityState != .dismissed
        }

        do {
            if let matchingActivity {
                activity = matchingActivity
                trackingStartedAt = matchingActivity.content.state.startedAtDate
                UserDefaults.standard.set(scannedToken, forKey: tokenStorageKey(for: matchingActivity))
            } else if ActivityAuthorizationInfo().areActivitiesEnabled {
                let startedAt = Date()
                trackingStartedAt = startedAt
                let orderURL = baseURL.appendingPathComponent("o").appendingPathComponent(scannedToken)
                let attributes = OrderAttributes(
                    orderID: order.id,
                    orderToken: scannedToken,
                    orderURL: orderURL.absoluteString,
                    number: order.number,
                    cafeName: Locale.current.language.languageCode?.identifier == "ar" ? order.cafe_name_ar : order.cafe_name,
                    shirtText: order.shirt_text,
                    brandPrimary: order.brand_primary
                )
                let state = order.contentState(trackingStartedAt: startedAt)
                activity = try Activity.request(
                    attributes: attributes,
                    content: .init(state: state, staleDate: Date().addingTimeInterval(900)),
                    pushType: .token
                )
                if let activity {
                    UserDefaults.standard.set(scannedToken, forKey: tokenStorageKey(for: activity))
                }
            } else {
                trackingStartedAt = Date()
                error = String(localized: "Live Activities are disabled. Follow your order here.")
            }

            if let activity {
                trackingStartedAt = activity.content.state.startedAtDate
                observePushToken(for: activity)
            }
        } catch {
            self.error = String(localized: "Could not start the lock screen card. Keep this page open.")
        }

        // Polling keeps this order usable when Live Activities or APNs are unavailable.
        startPolling()
    }

    private func tokenStorageKey(for activity: Activity<OrderAttributes>) -> String {
        "daqqa.live-activity.order-token.\(activity.id)"
    }

    private func orderToken(for activity: Activity<OrderAttributes>) -> String? {
        if !activity.attributes.orderToken.isEmpty {
            return activity.attributes.orderToken
        }
        return UserDefaults.standard.string(forKey: tokenStorageKey(for: activity))
    }

    private func observePushToken(for activity: Activity<OrderAttributes>) {
        guard let orderToken = orderToken(for: activity) else { return }
        UserDefaults.standard.set(orderToken, forKey: tokenStorageKey(for: activity))

        if tokenTasks[activity.id] == nil {
            tokenTasks[activity.id] = Task { [weak self] in
                for await token in activity.pushTokenUpdates {
                    guard !Task.isCancelled else { return }
                    await self?.register(token, for: activity)
                }
            }
        }

        if let token = activity.pushToken {
            Task { [weak self] in await self?.register(token, for: activity) }
        }
    }

    private func stopObservingPushToken(for activity: Activity<OrderAttributes>) {
        tokenTasks[activity.id]?.cancel()
        tokenTasks[activity.id] = nil
    }

    private func startPolling() {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                guard !Task.isCancelled else { return }
                await self?.refresh()
            }
        }
    }

    private func refresh() async {
        guard let orderToken else { return }
        do {
            var request = URLRequest(url: baseURL.appendingPathComponent("api/o/\(orderToken)"))
            request.cachePolicy = .reloadIgnoringLocalCacheData
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                throw URLError(.badServerResponse)
            }

            let fresh = try JSONDecoder().decode(CustomerOrder.self, from: data)
            guard fresh.version >= (order?.version ?? 0) else { return }
            order = fresh

            guard let activity else { return }
            let startedAt = trackingStartedAt ?? activity.content.state.startedAtDate
            let state = fresh.contentState(trackingStartedAt: startedAt)

            if fresh.isTerminal {
                await activity.end(
                    .init(state: state, staleDate: nil),
                    dismissalPolicy: .default
                )
                stopObservingPushToken(for: activity)
                pollTask?.cancel()
                tracking = false
            } else if fresh.version > activity.content.state.version {
                await activity.update(.init(state: state, staleDate: Date().addingTimeInterval(900)))
            }
        } catch {
            self.error = String(localized: "Connection interrupted. Please check the pickup display.")
        }
    }

    private func register(_ token: Data, for activity: Activity<OrderAttributes>) async {
        guard let orderToken = orderToken(for: activity) else { return }
        #if APPCLIP
        let target = "clip"
        #else
        let target = "app"
        #endif

        let preferredLocale = Locale.current.language.languageCode?.identifier ?? "en"
        let deviceLocale = ["ar", "tr"].contains(preferredLocale) ? preferredLocale : "en"
        let body: [String: Any] = [
            "platform": "ios_live_activity",
            "deviceId": stableDeviceID(for: activity).uuidString,
            "locale": deviceLocale,
            "token": token.map { String(format: "%02x", $0) }.joined(),
            "target": target,
            "startedAt": Int(activity.content.state.startedAtDate.timeIntervalSince1970)
        ]

        for attempt in 0..<5 {
            if Task.isCancelled { return }
            do {
                var request = URLRequest(url: baseURL.appendingPathComponent("api/o/\(orderToken)/subscribe"))
                request.httpMethod = "POST"
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.httpBody = try JSONSerialization.data(withJSONObject: body)
                let (_, response) = try await URLSession.shared.data(for: request)
                guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                    throw URLError(.badServerResponse)
                }
                if self.orderToken == orderToken {
                    tracking = true
                    error = nil
                }
                return
            } catch {
                try? await Task.sleep(nanoseconds: UInt64(1 << attempt) * 1_000_000_000)
            }
        }

        if self.orderToken == orderToken {
            error = String(localized: "Background alerts could not connect. Keep this view open or check the pickup display.")
        }
    }

    private func stableDeviceID(for activity: Activity<OrderAttributes>) -> UUID {
        let key = "daqqa.live-activity.device-id.\(activity.id)"
        if let stored = UserDefaults.standard.string(forKey: key), let id = UUID(uuidString: stored) {
            return id
        }
        let id = UUID()
        UserDefaults.standard.set(id.uuidString, forKey: key)
        return id
    }
}
