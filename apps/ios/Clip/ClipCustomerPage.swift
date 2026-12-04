import SwiftUI
import WebKit
import UIKit

struct ClipCustomerPage: View {
    @ObservedObject var session: OrderSession

    var body: some View {
        Group {
            if let url = session.customerPageURL {
                CustomerOrderWebView(url: url)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(red: 1, green: 0.975, blue: 0.94))
            }
        }
    }
}

private struct CustomerOrderWebView: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> WKWebView {
        let webView = WKWebView(frame: .zero)
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 1, green: 0.975, blue: 0.94, alpha: 1)
        webView.scrollView.backgroundColor = webView.backgroundColor
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        guard webView.url != url else { return }
        webView.load(URLRequest(url: url))
    }
}
