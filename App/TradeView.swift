import SwiftUI

/// The practice terminal (virtual money) from the PC app, running inside the phone app.
struct TradeView: View {
    var body: some View {
        WebView(dataFile: "terminal.html")
            .ignoresSafeArea(edges: .bottom)
            .background(Theme.bg)
    }
}
