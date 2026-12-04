import SwiftUI
import ActivityKit
import OSLog

@MainActor
final class OrderSession: ObservableObject {
    @Published var order: CustomerOrder?
    @Published var error: String?
    @Published var tracking = false
    @Published var customerPageURL: URL?

    private var activity: Activity<OrderAttributes>?
    private var tokenTasks: [String: Task<Void, Never>] = [:]
    private var pollTask: Task<Void, Never>?
    private var orderToken: String?
    private var trackingStartedAt: Date?
    private let liveActivityLogger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "Daqqa",
        category: "LiveActivity"
    )

    private var baseURL: URL {
        URL(string: Bundle.main.object(forInfoDictionaryKey: "DaqqaOrigin") as? String ?? "https://example.invalid")!
    }

    func open(_ url: URL) async {
        guard url.scheme == "https",
              url.host == baseURL.host,
              url.pathComponents.count == 3,
              url.pathComponents[1] == "o",
              url.lastPathComponent.range(of: "^[a-f0-9]{64}$", options: .regularExpression) != nil else {
            customerPageURL = nil
            liveActivityLogger.error("startup_stopped stage=url_validation")
            error = String(localized: "Scan a valid Daqqa order QR code.")
            return
        }

        liveActivityLogger.info("startup_stage=url_validated isAppClip=\(Self.isAppClip, privacy: .public)")

        let scannedToken = url.lastPathComponent
        customerPageURL = url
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
        guard let order else {
            liveActivityLogger.error("startup_stopped stage=order_load")
            return
        }
        guard !order.isTerminal else {
            liveActivityLogger.error("startup_stopped stage=terminal_order status=\(order.status, privacy: .public)")
            return
        }

        liveActivityLogger.info("startup_stage=order_validated status=\(order.status, privacy: .public) version=\(order.version, privacy: .public)")

        let matchingActivity = Activity<OrderAttributes>.activities.first {
            $0.attributes.orderID == order.id &&
            ($0.attributes.orderToken == scannedToken || $0.attributes.orderToken.isEmpty) &&
            $0.activityState != .ended &&
            $0.activityState != .dismissed
        }

        let authorization = ActivityAuthorizationInfo()
        liveActivityLogger.info(
            "activitykit_state enabled=\(authorization.areActivitiesEnabled, privacy: .public) existingCount=\(Activity<OrderAttributes>.activities.count, privacy: .public) matchingExisting=\(matchingActivity != nil, privacy: .public) infoSupportsLiveActivities=\(Bundle.main.object(forInfoDictionaryKey: "NSSupportsLiveActivities") as? Bool ?? false, privacy: .public)"
        )

        do {
            if let matchingActivity {
                activity = matchingActivity
                trackingStartedAt = matchingActivity.content.state.startedAtDate
                UserDefaults.standard.set(scannedToken, forKey: tokenStorageKey(for: matchingActivity))
                liveActivityLogger.info("activity_reused state=\(String(describing: matchingActivity.activityState), privacy: .public)")
            } else if authorization.areActivitiesEnabled {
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
                liveActivityLogger.info("activity_request_started")
                activity = try Activity.request(
                    attributes: attributes,
                    content: .init(state: state, staleDate: Date().addingTimeInterval(900)),
                    pushType: .token
                )
                if let activity {
                    UserDefaults.standard.set(scannedToken, forKey: tokenStorageKey(for: activity))
                    let activities = Activity<OrderAttributes>.activities
                    liveActivityLogger.info(
                        "activity_request_succeeded state=\(String(describing: activity.activityState), privacy: .public) pushTokenAvailable=\(activity.pushToken != nil, privacy: .public) listedAfterRequest=\(activities.contains(where: { $0.id == activity.id }), privacy: .public) activityCountAfterRequest=\(activities.count, privacy: .public)"
                    )
                } else {
                    liveActivityLogger.error("activity_request_returned_nil")
                }
            } else {
                trackingStartedAt = Date()
                liveActivityLogger.error("startup_stopped stage=activitykit_disabled")
                error = String(localized: "Live Activities are disabled. Follow your order here.")
            }

            if let activity {
                trackingStartedAt = activity.content.state.startedAtDate
                observePushToken(for: activity)
            } else {
                liveActivityLogger.error("startup_stopped stage=no_activity_after_request")
            }
        } catch {
            liveActivityLogger.error("activity_request_failed error=\(String(describing: error), privacy: .public)")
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
        guard let orderToken = orderToken(for: activity) else {
            liveActivityLogger.error("push_token_observation_stopped stage=order_token_unavailable")
            return
        }
        liveActivityLogger.info("push_token_observation_started tokenAvailable=\(activity.pushToken != nil, privacy: .public)")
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
                let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
                liveActivityLogger.error("order_fetch_rejected status=\(statusCode, privacy: .public)")
                throw URLError(.badServerResponse)
            }

            let fresh = try JSONDecoder().decode(CustomerOrder.self, from: data)
            guard fresh.version >= (order?.version ?? 0) else { return }
            order = fresh
            liveActivityLogger.info("order_fetch_succeeded status=\(fresh.status, privacy: .public) terminal=\(fresh.isTerminal, privacy: .public)")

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
            let failure = error as NSError
            liveActivityLogger.error("order_fetch_failed domain=\(failure.domain, privacy: .public) code=\(failure.code, privacy: .public)")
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
                liveActivityLogger.info("device_registration_attempt number=\(attempt + 1, privacy: .public) target=\(target, privacy: .public)")
                var request = URLRequest(url: baseURL.appendingPathComponent("api/o/\(orderToken)/subscribe"))
                request.httpMethod = "POST"
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.httpBody = try JSONSerialization.data(withJSONObject: body)
                let (_, response) = try await URLSession.shared.data(for: request)
                let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
                guard statusCode == 200 else {
                    liveActivityLogger.error("device_registration_rejected status=\(statusCode, privacy: .public)")
                    throw URLError(.badServerResponse)
                }
                liveActivityLogger.info("device_registration_succeeded")
                if self.orderToken == orderToken {
                    tracking = true
                    error = nil
                }
                return
            } catch {
                liveActivityLogger.error("device_registration_failed attempt=\(attempt + 1, privacy: .public) error=\(String(describing: error), privacy: .public)")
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

    private static var isAppClip: Bool {
        #if APPCLIP
        true
        #else
        false
        #endif
    }
}
