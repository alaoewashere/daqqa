import SwiftUI
@main struct DaqqaApp: App {
    @StateObject private var session = OrderSession()
    var body: some Scene { WindowGroup { OrderView(session:session).onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in if let url=activity.webpageURL { Task { await session.open(url) } } }.onOpenURL { url in Task { await session.open(url) } } } }
}
