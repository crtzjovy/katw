import SwiftUI
import PhotosUI

struct ChatMsg: Identifiable {
    let id = UUID()
    let mine: Bool
    let text: String
    var direction: String? = nil
}

struct SignalsView: View {
    @State private var messages: [ChatMsg] = [
        ChatMsg(mine: false, text:
            "Hi, I'm the Nector bot. Type a pair for a 1-minute reading (EUR/USD, gold, GBPUSD USDJPY), or type scan for the seven major pairs. " +
            "You can also send me a screenshot of any chart, or just ask me anything about trading.\n\n" + riskNote)
    ]
    @State private var input = ""
    @State private var busy = false
    @State private var photoItem: PhotosPickerItem? = nil
    @State private var attached: UIImage? = nil
    private let chat = ClaudeAPI.Chat()

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(messages) { m in bubble(m).id(m.id) }
                            if busy {
                                HStack { ProgressView(); Text("Working...").foregroundColor(Theme.muted); Spacer() }
                                    .padding(.horizontal)
                            }
                        }
                        .padding()
                    }
                    .onChange(of: messages.count) { _ in
                        if let last = messages.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } }
                    }
                }
                if let img = attached {
                    HStack {
                        Image(uiImage: img).resizable().scaledToFit().frame(height: 60).clipShape(RoundedRectangle(cornerRadius: 6))
                        Button("Remove") { attached = nil; photoItem = nil }.font(.footnote)
                        Spacer()
                    }
                    .padding(.horizontal)
                    .padding(.top, 6)
                }
                HStack(spacing: 8) {
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Image(systemName: "photo").font(.title3)
                    }
                    TextField(attached == nil ? "Pair, scan, or a question" : "Optional note, e.g. EUR/USD 5 minute", text: $input)
                        .textFieldStyle(.roundedBorder)
                        .submitLabel(.send)
                        .onSubmit { Task { await send() } }
                    Button { Task { await send() } } label: {
                        Image(systemName: "arrow.up.circle.fill").font(.title)
                    }
                    .disabled(busy)
                }
                .padding(10)
                .background(Theme.panel)
            }
            .background(Theme.bg)
            .navigationTitle("Signals")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("New chat") { chat.clear(); messages = [messages[0]] }
                }
            }
            .onChange(of: photoItem) { item in
                guard let item = item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let img = UIImage(data: data) { attached = img }
                }
            }
        }
    }

    @ViewBuilder
    private func bubble(_ m: ChatMsg) -> some View {
        HStack {
            if m.mine { Spacer(minLength: 40) }
            VStack(alignment: .leading, spacing: 6) {
                if let d = m.direction {
                    Text(d).font(.title2.bold()).foregroundColor(Theme.color(for: d))
                }
                Text(m.text).textSelection(.enabled)
            }
            .padding(12)
            .background(m.mine ? Theme.accent.opacity(0.25) : Theme.panel)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            if !m.mine { Spacer(minLength: 40) }
        }
    }

    private func add(_ mine: Bool, _ text: String, direction: String? = nil) {
        messages.append(ChatMsg(mine: mine, text: text, direction: direction))
    }

    private func send() async {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if busy { return }
        if text.isEmpty && attached == nil { return }
        input = ""
        busy = true
        defer { busy = false }

        let aKey = Keychain.anthropicKey
        let tKey = Keychain.twelveDataKey

        // Screenshot
        if let img = attached {
            add(true, text.isEmpty ? "(screenshot)" : text + " (screenshot)")
            attached = nil
            photoItem = nil
            if aKey.isEmpty { add(false, "To read a screenshot I need an Anthropic key. Add it in Profile > Keys, then send the picture again."); return }
            let r = await ClaudeAPI.readChart(img, note: text, key: aKey)
            if let e = r.error { add(false, e) } else { add(false, r.text, direction: r.direction) }
            return
        }

        add(true, text)
        let lower = text.lowercased()
        let wantsScan = lower.contains("scan") || lower.contains("majors") || lower == "all" || lower == "best"
        let pairs = SignalEngine.findPairs(text)
        var live = ""

        if wantsScan || !pairs.isEmpty {
            if tKey.isEmpty {
                add(false, "For live readings I need a free Twelve Data key (twelvedata.com). Add it in Profile > Keys.")
                return
            }
            let results: [SignalResult]
            if wantsScan {
                results = await SignalEngine.scan(key: tKey)
            } else {
                results = await SignalEngine.analyze(pairs, key: tKey)
            }
            live = results.map { SignalEngine.describe($0) }.joined(separator: "\n")
            if aKey.isEmpty {
                add(false, live + "\nThis is an indicator reading, not a prediction. Add an Anthropic key in Profile > Keys to chat about it.")
                return
            }
        }

        if aKey.isEmpty {
            add(false, "To chat freely I need an Anthropic key (console.anthropic.com > API keys). Add it in Profile > Keys.")
            return
        }
        let (reply, err) = await chat.ask(text, live: live, key: aKey)
        if let r = reply { add(false, r) } else { add(false, err ?? "Something went wrong. Try again.") }
    }
}
