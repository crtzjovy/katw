import Foundation
import UIKit

struct ChartReading {
    var direction = "WAIT"
    var text = ""
    var error: String? = nil
}

enum ClaudeAPI {
    static let model = "claude-sonnet-5-5"

    private static func post(_ body: [String: Any], key: String, timeout: TimeInterval) async -> (String?, String?) {
        guard let url = URL(string: "https://api.anthropic.com/v1/messages"),
              let payload = try? JSONSerialization.data(withJSONObject: body) else {
            return (nil, "Could not prepare the request.")
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = timeout
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.setValue(key, forHTTPHeaderField: "x-api-key")
        req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        req.httpBody = payload
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            if code == 401 { return (nil, "The Anthropic key was not accepted. Add a new one in Profile > Keys.") }
            if code != 200 {
                if let e = obj?["error"] as? [String: Any], let m = e["message"] as? String {
                    return (nil, "The service said: " + m)
                }
                return (nil, "The service returned an error (\(code)).")
            }
            var text = ""
            if let blocks = obj?["content"] as? [[String: Any]] {
                for b in blocks where (b["type"] as? String) == "text" {
                    text += (b["text"] as? String) ?? ""
                }
            }
            text = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if text.isEmpty { return (nil, "The answer came back empty. Try again.") }
            return (text, nil)
        } catch {
            return (nil, "Could not reach the service: \(error.localizedDescription)")
        }
    }

    // MARK: chat

    private static let systemPrompt =
        "You are Nector bot, the friendly assistant inside Nector, a study app for forex and short-term trading " +
        "(its Olymp Trade tab shows the Olymp Trade chart and reads it from a screenshot). Chat naturally, like a knowledgeable coach talking to a friend. " +
        "Answer any question the user asks: trading ideas, indicators, risk management, how to read a signal, and general questions too. " +
        "Plain text only: no markdown, no asterisks, no headings. Short paragraphs. Keep answers under about 150 words unless the user asks for more detail.\n" +
        "HONESTY RULES: never promise or guarantee wins, and never call a signal perfect or certain. Short-term trading (1 to 5 minute trades) is risky and most retail traders lose money; " +
        "say so plainly when it matters, and encourage a demo account, small stakes and a daily loss limit. You never place trades. " +
        "If live data from the app is included under 'LIVE DATA', use it and do not invent prices, readings or results; " +
        "say that a reading is for the forming candle and goes stale within a minute. " +
        "If the user wants a signal and no live data is included, tell them to type a pair such as EUR/USD, or type scan.\n" +
        "HOW THE APP WORKS: Signals tab: type a pair for a 1-minute reading, or scan for the seven major pairs. A reading runs seven checks " +
        "(EMA order, EMA slope, MACD momentum, RSI room, Bollinger room, trend strength, candle follow-through). Grade A means all seven agree; " +
        "grade B means six agree including the core trend checks. A scan also needs the 5-minute trend to agree. " +
        "Olymp Trade tab: open the pair on a chart, press Analyze, and the picture of the chart is read. Won, Lost and History record results."

    final class Chat {
        private var turns: [[String: String]] = []     // role, content
        private let maxTurns = 20

        func clear() { turns.removeAll() }

        func ask(_ text: String, live: String, key: String) async -> (String?, String?) {
            let content = live.isEmpty ? text : text + "\n\nLIVE DATA (from the app, just now):\n" + live
            turns.append(["role": "user", "content": content])
            while turns.count > maxTurns { turns.removeFirst() }
            while let f = turns.first, f["role"] != "user" { turns.removeFirst() }
            let body: [String: Any] = [
                "model": ClaudeAPI.model,
                "max_tokens": 700,
                "system": ClaudeAPI.systemPrompt,
                "messages": turns
            ]
            let (reply, err) = await ClaudeAPI.post(body, key: key, timeout: 60)
            if let r = reply {
                let clean = r.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "##", with: "")
                turns.append(["role": "assistant", "content": clean])
                return (clean, nil)
            }
            if let last = turns.last, last["role"] == "user" { turns.removeLast() }   // let the user retry
            return (nil, err)
        }
    }

    // MARK: chart screenshots

    static func readChart(_ image: UIImage, note: String, key: String) async -> ChartReading {
        var r = ChartReading()
        guard let (data, media) = encode(image) else { r.error = "Could not prepare the picture."; return r }
        let prompt =
            "You are the chart-reading helper inside Nector, a trading education app. The picture is a screenshot of a price chart. " +
            "Read it like a careful technical analyst: say which instrument and timeframe you can see (say 'not visible' if unclear), " +
            "describe the trend and the last few candles, name nearby support and resistance, and mention any indicators drawn on the chart " +
            "(moving averages, RSI, MACD, Bollinger Bands and so on). Then give a reading. " +
            "FORMAT: the first line is exactly one word: BUY, SELL or WAIT. After it write 4 to 7 short plain-text lines of reasons " +
            "(no markdown, no asterisks; a leading '-' is fine). Choose WAIT if the picture is unclear, is not a price chart, or the signs conflict. " +
            "Never claim certainty: this is a reading of what the screenshot shows, not a prediction. " +
            "The user's note (may be empty): " + note
        let source: [String: Any] = ["type": "base64", "media_type": media, "data": data.base64EncodedString()]
        let content: [[String: Any]] = [
            ["type": "image", "source": source],
            ["type": "text", "text": prompt]
        ]
        let body: [String: Any] = [
            "model": model,
            "max_tokens": 900,
            "messages": [["role": "user", "content": content]]
        ]
        let (text, err) = await post(body, key: key, timeout: 90)
        guard let all = text else { r.error = err ?? "No answer."; return r }
        let lines = all.replacingOccurrences(of: "\r", with: "").components(separatedBy: "\n")
        let first = (lines.first ?? "").uppercased().trimmingCharacters(in: CharacterSet(charactersIn: "*# .:\t"))
        if first == "BUY" || first == "SELL" || first == "WAIT" {
            r.direction = first
            r.text = lines.dropFirst().joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            r.direction = "WAIT"
            r.text = all
        }
        r.text = r.text.replacingOccurrences(of: "**", with: "")
        return r
    }

    // Shrinks big pictures (longest side 1600 px) and encodes as PNG, or JPEG if still too large.
    private static func encode(_ src: UIImage) -> (Data, String)? {
        let w = src.size.width, h = src.size.height
        let scale = min(1.0, 1600.0 / max(w, h, 1))
        let size = CGSize(width: max(1, (w * scale).rounded()), height: max(1, (h * scale).rounded()))
        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 1
        fmt.opaque = true
        let img = UIGraphicsImageRenderer(size: size, format: fmt).image { _ in
            UIColor.white.setFill()
            UIRectFill(CGRect(origin: .zero, size: size))
            src.draw(in: CGRect(origin: .zero, size: size))
        }
        if let png = img.pngData(), png.count <= 4_000_000 { return (png, "image/png") }
        if let jpg = img.jpegData(compressionQuality: 0.8) { return (jpg, "image/jpeg") }
        return nil
    }
}
