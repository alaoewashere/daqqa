import SwiftUI

@main
struct DaqqaApp: App {
    @StateObject private var session = OrderSession()

    var body: some Scene {
        WindowGroup {
            Group {
                #if APPCLIP
                ClipCustomerPage(session: session)
                #else
                OrderView(session: session)
                #endif
            }
            .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                guard let url = activity.webpageURL else { return }
                Task { await session.open(url) }
            }
            .onOpenURL { url in
                Task { await session.open(url) }
            }
        }
    }
}
