import SwiftUI
struct OrderView: View {
    @ObservedObject var session: OrderSession
    @State private var link = ""
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Text("daqqa.").font(.largeTitle.bold()).foregroundStyle(Color(red:0.75,green:0.24,blue:0.16))
                if let order=session.order {
                    Text(Locale.current.language.languageCode?.identifier == "ar" ? order.cafe_name_ar : order.cafe_name).font(.title2)
                    Text("#\(order.number)").font(.system(size:88,weight:.bold,design:.rounded)).monospacedDigit().minimumScaleFactor(0.5)
                    Text(order.state.label).font(.title2.bold())
                    Image("Mascot").resizable().scaledToFit().frame(maxWidth:190).accessibilityHidden(true)
                    Text(session.tracking ? "Lock screen updates connected" : "Connecting your order…").foregroundStyle(.secondary)
                } else {
                    Image("Mascot").resizable().scaledToFit().frame(maxWidth:190).accessibilityHidden(true)
                    Text("Your phone. Your pager.").font(.title2.bold())
                    Text("Scan the QR at the counter, or paste your order link.").multilineTextAlignment(.center)
                    TextField("Order link",text:$link).textContentType(.URL).keyboardType(.URL).autocorrectionDisabled().textInputAutocapitalization(.never).padding().background(.white,in:RoundedRectangle(cornerRadius:18))
                    Button("Track order") { if let url=URL(string:link){ Task { await session.open(url) } } }.buttonStyle(.borderedProminent)
                }
                if let error=session.error { Text(error).foregroundStyle(.secondary).accessibilityAddTraits(.updatesFrequently) }
                Text("Silent mode and Focus may suppress sound. Check the pickup display if you miss an alert.").font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }.padding(28)
        }.background(Color(red:1,green:0.975,blue:0.94)).tint(Color(red:0.75,green:0.24,blue:0.16))
    }
}
