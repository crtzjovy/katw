import SwiftUI

struct OlympView: View {
    @EnvironmentObject var state: AppState
    @StateObject private var holder = WebHolder()
    @State private var busy = false
    @State private var reading: ChartReading? = nil
    @State private var showReading = false
    @State private var showHistory = false
    @State private var message = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                WebView(url: URL(string: "https://olymptrade.com/platform"), desktop: true, holder: holder)
                VStack(spacing: 6) {
                    if !message.isEmpty {
                        Text(message).font(.footnote).foregroundColor(Theme.muted)
                    }
                    HStack(spacing: 8) {
                        Button {
                            Task { await analyze() }
                        } label: {
                            if busy { ProgressView() } else { Text("Analyze this chart") }
                        }
                        .buttonStyle(AccentButtonStyle())
                        .disabled(busy)
                        Button("Won") { close("Won") }
                            .buttonStyle(.bordered).tint(Theme.accent)
                        Button("Lost") { close("Lost") }
                            .buttonStyle(.bordered).tint(Theme.down)
                        Button { showHistory = true } label: { Image(systemName: "list.bullet.rectangle") }
                            .buttonStyle(.bordered)
                    }
                }
                .padding(10)
                .background(Theme.panel)
            }
            .navigationTitle("Olymp Trade")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showReading) {
                ReadingSheet(reading: reading)
            }
            .sheet(isPresented: $showHistory) {
                HistoryView()
            }
        }
    }

    private func close(_ result: String) {
        message = state.closeLatest(result) ? "Marked your latest open trade as \(result)." : "No open trade to mark."
    }

    private func analyze() async {
        let key = Keychain.anthropicKey
        if key.isEmpty { message = "Add your Anthropic key in Profile > Keys first."; return }
        busy = true
        defer { busy = false }
        guard let img = await holder.snapshot() else { message = "Could not take a picture of the chart. Open a chart first."; return }
        let r = await ClaudeAPI.readChart(img, note: "Olymp Trade chart", key: key)
        message = ""
        reading = r
        if r.error == nil && (r.direction == "BUY" || r.direction == "SELL") {
            state.addTrade(source: "Chart reading", direction: r.direction)
        }
        showReading = true
    }
}

struct ReadingSheet: View {
    let reading: ChartReading?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let r = reading {
                    if let e = r.error {
                        Text(e).foregroundColor(Theme.down)
                    } else {
                        Text(r.direction).font(.system(size: 44, weight: .heavy)).foregroundColor(Theme.color(for: r.direction))
                        Text(r.text)
                        Text("A reading of the picture, not a prediction. " + riskNote)
                            .font(.caption).foregroundColor(Theme.muted)
                    }
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Theme.bg)
        .presentationDetents([.medium, .large])
    }
}

struct HistoryView: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss

    private let fmt: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .short
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        NavigationStack {
            let c = state.counts
            let decided = c.won + c.lost
            List {
                Section {
                    Text("Won \(c.won) · Lost \(c.lost) · Open \(c.open)" +
                         (decided > 0 ? " · Win rate \(Int((Double(c.won) / Double(decided) * 100).rounded()))%" : ""))
                }
                Section("Trades") {
                    ForEach(state.trades) { t in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(t.direction).bold().foregroundColor(Theme.color(for: t.direction))
                                Text(fmt.string(from: t.date) + " · " + t.source)
                                    .font(.caption).foregroundColor(Theme.muted)
                            }
                            Spacer()
                            Menu(t.result ?? "Open") {
                                Button("Won") { state.setResult(t.id, "Won") }
                                Button("Lost") { state.setResult(t.id, "Lost") }
                                Button("Open") { state.setResult(t.id, nil) }
                            }
                        }
                    }
                    .onDelete { offsets in
                        let list = state.trades
                        for i in offsets { state.deleteTrade(list[i].id) }
                    }
                }
            }
            .navigationTitle("History")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) { Button("Done") { dismiss() } }
            }
        }
    }
}
