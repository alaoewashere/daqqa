import ActivityKit
import WidgetKit
import SwiftUI
struct OrderLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: OrderAttributes.self) { context in
            HStack(spacing:16) {
                VStack(alignment:.leading,spacing:6) {
                    Text(context.attributes.cafeName).font(.headline)
                    Text("#\(context.attributes.number)").font(.system(.largeTitle,design:.rounded).bold()).monospacedDigit()
                    Text(context.state.label).font(.subheadline)
                    if context.isStale { Text("Check the pickup display").font(.caption) }
                }
                Spacer()
                VStack {
                    Image("Mascot").resizable().scaledToFit().frame(width:70,height:80)
                    Text(context.attributes.shirtText).font(.caption2.bold()).lineLimit(1)
                }.accessibilityHidden(true)
            }.padding(20).activityBackgroundTint(context.state.isReady ? Color(red:0.88,green:0.96,blue:0.89) : Color(red:1,green:0.975,blue:0.94)).activitySystemActionForegroundColor(.black)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Text("#\(context.attributes.number)").font(.title.bold()).monospacedDigit() }
                DynamicIslandExpandedRegion(.trailing) { Image(systemName:context.state.isReady ? "checkmark.circle.fill" : "cup.and.saucer.fill").foregroundStyle(context.state.isReady ? .green : .orange) }
                DynamicIslandExpandedRegion(.bottom) { VStack { Text(context.attributes.cafeName).font(.headline); Text(context.state.label) } }
            } compactLeading: { Image(systemName:context.state.isReady ? "checkmark.circle.fill" : "cup.and.saucer.fill") } compactTrailing: { Text("\(context.attributes.number)").monospacedDigit() } minimal: { Text("\(context.attributes.number)").monospacedDigit() }
        }
    }
}
@main struct DaqqaWidgets: WidgetBundle { var body: some Widget { OrderLiveActivity() } }
