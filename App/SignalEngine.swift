import Foundation

struct SignalResult {
    var symbol = ""
    var inst: Instrument? = nil
    var direction = "WAIT"
    var grade = ""
    var score = 0
    var strength = 0.0
    var price = 0.0
    var lastBar = Date.distantPast
    var stale = false
    var reasons: [String] = []
    var error: String? = nil
    var higher = ""            // note about the 5-minute trend, filled by scan
}

enum SignalEngine {
    static let gates = 7

    // MARK: pairs

    static func supported(_ i: Instrument) -> Bool {
        if i.group == "Oil, indices, crypto" { return i.id == "BTCUSD" || i.id == "ETHUSD" }
        return true
    }

    static func symbol(_ i: Instrument) -> String {
        String(i.id.prefix(3)) + "/" + String(i.id.suffix(3))
    }

    static let majors = ["EURUSD", "GBPUSD", "USDJPY", "USDCHF", "AUDUSD", "USDCAD", "NZDUSD"]

    static func findPairs(_ text: String) -> [Instrument] {
        var t = String(text.uppercased().filter { $0.isLetter || $0.isNumber })
        let swaps = [("EURO", "EUR"), ("POUND", "GBP"), ("YEN", "JPY"), ("FRANC", "CHF"),
                     ("BITCOIN", "BTCUSD"), ("ETHEREUM", "ETHUSD"), ("SILVER", "XAGUSD"), ("GOLD", "XAUUSD")]
        for (a, b) in swaps { t = t.replacingOccurrences(of: a, with: b) }
        if t.contains("BTC") && !t.contains("BTCUSD") { t = t.replacingOccurrences(of: "BTC", with: "BTCUSD") }
        if t.contains("ETH") && !t.contains("ETHUSD") { t = t.replacingOccurrences(of: "ETH", with: "ETHUSD") }
        var found: [(Int, Instrument)] = []
        for i in Markets.all where supported(i) {
            if let r = t.range(of: i.id) {
                found.append((t.distance(from: t.startIndex, to: r.lowerBound), i))
            }
        }
        return found.sorted { $0.0 < $1.0 }.map { $0.1 }
    }

    // MARK: download

    private static let dateFormat: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return f
    }()

    private static func download(_ symbols: String, interval: String, key: String) async -> (Any?, String?) {
        var comps = URLComponents(string: "https://api.twelvedata.com/time_series")!
        comps.queryItems = [
            URLQueryItem(name: "symbol", value: symbols),
            URLQueryItem(name: "interval", value: interval),
            URLQueryItem(name: "outputsize", value: "120"),
            URLQueryItem(name: "timezone", value: "UTC"),
            URLQueryItem(name: "apikey", value: key)
        ]
        var req = URLRequest(url: comps.url!)
        req.timeoutInterval = 15
        do {
            let (data, _) = try await URLSession.shared.data(for: req)
            guard let obj = try? JSONSerialization.jsonObject(with: data) else {
                return (nil, "The price service sent an empty answer.")
            }
            return (obj, nil)
        } catch {
            return (nil, "No internet connection to the price service (\(error.localizedDescription)).")
        }
    }

    // Closes oldest -> newest, plus the time of the newest candle.
    private static func parseSeries(_ j: [String: Any], _ symbol: String) -> (closes: [Double], last: Date, error: String?) {
        if let st = j["status"] as? String, st == "error" {
            return ([], .distantPast, "Price service: " + ((j["message"] as? String) ?? "unknown error"))
        }
        guard let vals = j["values"] as? [[String: Any]], !vals.isEmpty else {
            return ([], .distantPast, "The price service sent no candles for \(symbol).")
        }
        var closes: [Double] = []
        for row in vals.reversed() {      // newest first in the answer
            if let s = row["close"] as? String, let v = Double(s) { closes.append(v) }
        }
        var last = Date.distantPast
        if let s = vals.first?["datetime"] as? String {
            last = dateFormat.date(from: s) ?? dateFormat.date(from: s + " 00:00:00") ?? .distantPast
        }
        return (closes, last, nil)
    }

    private static func finish(_ r: inout SignalResult, _ closesIn: [Double], _ last: Date) {
        var closes = closesIn
        if closes.count < 60 { r.error = "Only \(closes.count) candles came back; I need at least 60."; return }
        r.lastBar = last
        r.stale = Date().timeIntervalSince(last) > 300
        r.price = closes[closes.count - 1]
        // The newest candle may still be forming, so ignore it.
        if Date().timeIntervalSince(last) < 60 { closes.removeLast() }
        evaluate(closes, &r)
    }

    /// Reads many pairs with ONE web request. Twelve Data still charges one credit per pair.
    static func analyze(_ insts: [Instrument], key: String) async -> [SignalResult] {
        let syms = insts.map { symbol($0) }.joined(separator: ",")
        let (obj, err) = await download(syms, interval: "1min", key: key)
        var out: [SignalResult] = []
        let top = obj as? [String: Any]
        var globalErr = err
        if globalErr == nil, let top = top, (top["status"] as? String) == "error" {
            globalErr = "Price service: " + ((top["message"] as? String) ?? "unknown error")
        }
        if globalErr == nil && top == nil { globalErr = "The price service sent an empty answer." }
        for inst in insts {
            var r = SignalResult()
            r.symbol = symbol(inst)
            r.inst = inst
            if let e = globalErr { r.error = e; out.append(r); continue }
            var one = top!
            if insts.count > 1 {
                guard let sub = top![r.symbol] as? [String: Any] else {
                    r.error = "The price service sent no data for \(r.symbol)."
                    out.append(r); continue
                }
                one = sub
            }
            let p = parseSeries(one, r.symbol)
            if let e = p.error { r.error = e } else { finish(&r, p.closes, p.last) }
            out.append(r)
        }
        return out
    }

    /// Direction of the 5-minute trend: BUY, SELL or WAIT, with a short reason when WAIT.
    static func higherTrend(_ inst: Instrument, key: String) async -> (String, String) {
        let (obj, err) = await download(symbol(inst), interval: "5min", key: key)
        if let e = err { return ("WAIT", e) }
        guard let j = obj as? [String: Any] else { return ("WAIT", "No 5-minute data.") }
        let p = parseSeries(j, symbol(inst))
        if let e = p.error { return ("WAIT", e) }
        var c = p.closes
        if c.count < 60 { return ("WAIT", "Not enough 5-minute candles.") }
        if Date().timeIntervalSince(p.last) > 600 { return ("WAIT", "5-minute data is old.") }
        if Date().timeIntervalSince(p.last) < 300 { c.removeLast() }
        let n = c.count
        let e9 = ema(c, 9), e21 = ema(c, 21), e50 = ema(c, 50)
        if e9[n-1] > e21[n-1] && e21[n-1] > e50[n-1] && c[n-1] > e21[n-1] { return ("BUY", "") }
        if e9[n-1] < e21[n-1] && e21[n-1] < e50[n-1] && c[n-1] < e21[n-1] { return ("SELL", "") }
        return ("WAIT", "5-minute chart has no clear trend.")
    }

    /// Scan of the seven majors. Keeps the 5-minute trend check for pairs that show a signal.
    static func scan(key: String) async -> [SignalResult] {
        let insts = majors.compactMap { id in Markets.all.first { $0.id == id } }
        var results = await analyze(insts, key: key)
        for i in results.indices where results[i].direction != "WAIT" && results[i].error == nil {
            if let inst = results[i].inst {
                let (dir, why) = await higherTrend(inst, key: key)
                if dir == results[i].direction {
                    results[i].higher = "5-minute trend agrees."
                } else {
                    results[i].higher = "5-minute trend does not agree" + (why.isEmpty ? "." : " (" + why + ")")
                    results[i].direction = "WAIT"
                    results[i].grade = ""
                }
            }
        }
        return results
    }

    // MARK: the seven checks

    private static func evaluate(_ c: [Double], _ r: inout SignalResult) {
        let n = c.count
        let e9 = ema(c, 9), e21 = ema(c, 21), e50 = ema(c, 50)
        let price = c[n - 1]

        let e12 = ema(c, 12), e26 = ema(c, 26)
        var macd = [Double](repeating: 0, count: n)
        for i in 0..<n { macd[i] = e12[i] - e26[i] }
        let sig = ema(macd, 9)
        let h = macd[n - 1] - sig[n - 1], hPrev = macd[n - 2] - sig[n - 2]
        let rsiV = rsi(c, 14)

        var mean = 0.0
        for i in (n - 20)..<n { mean += c[i] }
        mean /= 20
        var sq = 0.0
        for i in (n - 20)..<n { sq += (c[i] - mean) * (c[i] - mean) }
        let sd = (sq / 20).squareRoot()
        let pb = sd > 0 ? (price - (mean - 2 * sd)) / (4 * sd) : 0.5

        var path = 0.0
        for i in (n - 20)..<n { path += abs(c[i] - c[i - 1]) }
        let er = path > 0 ? abs(c[n - 1] - c[n - 21]) / path : 0

        let g = gates
        var up = [Bool](repeating: false, count: g)
        var dn = [Bool](repeating: false, count: g)
        var name = [String](repeating: "", count: g)
        var note = [String](repeating: "", count: g)

        name[0] = "Trend order"
        up[0] = e9[n-1] > e21[n-1] && e21[n-1] > e50[n-1]
        dn[0] = e9[n-1] < e21[n-1] && e21[n-1] < e50[n-1]
        note[0] = up[0] ? "EMA 9 > EMA 21 > EMA 50 (clean up-trend)" : dn[0] ? "EMA 9 < EMA 21 < EMA 50 (clean down-trend)" : "EMAs are tangled (no clean trend)"

        name[1] = "Trend slope"
        up[1] = e21[n-1] > e21[n-4] && e50[n-1] >= e50[n-4] && price > e21[n-1]
        dn[1] = e21[n-1] < e21[n-4] && e50[n-1] <= e50[n-4] && price < e21[n-1]
        note[1] = up[1] ? "EMA 21 is rising and price is above it" : dn[1] ? "EMA 21 is falling and price is below it" : "EMA 21 is flat or price is on the wrong side"

        name[2] = "MACD momentum"
        up[2] = h > 0 && h > hPrev
        dn[2] = h < 0 && h < hPrev
        note[2] = up[2] ? "MACD histogram positive and rising" : dn[2] ? "MACD histogram negative and falling" : "MACD momentum is fading or mixed"

        name[3] = "RSI room"
        up[3] = rsiV >= 50 && rsiV <= 68
        dn[3] = rsiV <= 50 && rsiV >= 32
        note[3] = "RSI " + String(format: "%.0f", rsiV) + (up[3] ? " (bullish, not overbought)" : dn[3] ? " (bearish, not oversold)" : " (wrong side, or already stretched)")

        name[4] = "Bollinger room"
        up[4] = pb > 0.5 && pb < 0.92
        dn[4] = pb < 0.5 && pb > 0.08
        note[4] = up[4] ? "Price is in the upper half of the bands with room left" : dn[4] ? "Price is in the lower half of the bands with room left" : "Price is on the wrong side or touching a band edge"

        name[5] = "Trend strength"
        up[5] = er >= 0.30
        dn[5] = er >= 0.30
        note[5] = "Efficiency " + String(format: "%.2f", er) + (er >= 0.30 ? " (market is trending)" : " (choppy: signals fail here)")

        name[6] = "Candle follow-through"
        up[6] = c[n-1] > c[n-2] && c[n-2] > c[n-3]
        dn[6] = c[n-1] < c[n-2] && c[n-2] < c[n-3]
        note[6] = up[6] ? "Last two closed candles both closed higher" : dn[6] ? "Last two closed candles both closed lower" : "Last two candles do not agree"

        let bull = up.filter { $0 }.count
        let bear = dn.filter { $0 }.count
        r.score = bull - bear
        r.strength = er

        // A = every check agrees. B = one check is missing, but trend order, slope, MACD and strength must agree.
        let coreUp = up[0] && up[1] && up[2] && up[5]
        let coreDn = dn[0] && dn[1] && dn[2] && dn[5]
        let buy = bull == g || (bull == g - 1 && coreUp)
        let sell = bear == g || (bear == g - 1 && coreDn)
        r.direction = buy ? "BUY" : sell ? "SELL" : "WAIT"
        r.grade = ""
        if buy { r.grade = bull == g ? "A" : "B" }
        if sell { r.grade = bear == g ? "A" : "B" }

        let lean = bull >= bear
        r.reasons = []
        for i in 0..<g {
            let ok = (buy || (!sell && lean)) ? up[i] : dn[i]
            r.reasons.append((ok ? "+1  " : " 0  ") + name[i] + ": " + note[i])
        }
        if r.direction == "WAIT" {
            r.reasons.append(" -  WAIT: only \(max(bull, bear)) of \(g) checks agree. A signal needs at least \(g - 1) (with the core trend checks).")
        }
    }

    private static func ema(_ v: [Double], _ n: Int) -> [Double] {
        var r = [Double](repeating: 0, count: v.count)
        let k = 2.0 / Double(n + 1)
        r[0] = v[0]
        for i in 1..<v.count { r[i] = v[i] * k + r[i - 1] * (1 - k) }
        return r
    }

    private static func rsi(_ c: [Double], _ n: Int) -> Double {
        var gain = 0.0, loss = 0.0
        for i in 1...n {
            let d = c[i] - c[i - 1]
            if d > 0 { gain += d } else { loss -= d }
        }
        gain /= Double(n); loss /= Double(n)
        if c.count > n + 1 {
            for i in (n + 1)..<c.count {
                let d = c[i] - c[i - 1]
                gain = (gain * Double(n - 1) + (d > 0 ? d : 0)) / Double(n)
                loss = (loss * Double(n - 1) + (d < 0 ? -d : 0)) / Double(n)
            }
        }
        if loss == 0 { return 100 }
        return 100 - 100 / (1 + gain / loss)
    }

    /// One readable block describing a reading, for the bot to talk about.
    static func describe(_ r: SignalResult) -> String {
        if let e = r.error { return "\(r.symbol): could not be read (\(e))" }
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        f.timeZone = TimeZone(identifier: "UTC")
        var s = "\(r.symbol) 1-minute: \(r.direction)" + (r.grade.isEmpty ? "" : " grade \(r.grade)")
        s += ", price \(String(format: "%g", r.price)), last candle \(f.string(from: r.lastBar)) UTC"
        if r.stale { s += " (OLD: market closed or data delayed)" }
        s += "\n"
        if !r.higher.isEmpty { s += "  " + r.higher + "\n" }
        for line in r.reasons { s += "  " + line.trimmingCharacters(in: .whitespaces) + "\n" }
        return s
    }
}
