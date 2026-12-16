import Foundation

struct Instrument: Identifiable, Hashable {
    let id: String
    let name: String
    let group: String
    let pip: Double        // price step counted as one pip (or point)
    let contract: Double   // units per 1.00 lot
    let price: Double      // approximate starting price, editable in the app
    let quoteUSD: Double   // value of 1 unit of the quote currency in USD
}

enum Markets {
    private static let usd: [String: Double] = [
        "USD": 1, "EUR": 1.085, "GBP": 1.27, "JPY": 1.0 / 150,
        "CHF": 1.13, "AUD": 0.66, "CAD": 0.73, "NZD": 0.60
    ]
    private static let names: [String: String] = [
        "USD": "US Dollar", "EUR": "Euro", "GBP": "British Pound", "JPY": "Japanese Yen",
        "CHF": "Swiss Franc", "AUD": "Australian Dollar", "CAD": "Canadian Dollar",
        "NZD": "New Zealand Dollar"
    ]

    private static func u(_ c: String) -> Double { usd[c] ?? 1 }
    private static func n(_ c: String) -> String { names[c] ?? c }

    private static func fx(_ s: String, _ group: String) -> Instrument {
        let b = String(s.prefix(3)), q = String(s.suffix(3))
        return Instrument(id: s, name: n(b) + " / " + n(q), group: group,
                          pip: q == "JPY" ? 0.01 : 0.0001, contract: 100000,
                          price: u(b) / u(q), quoteUSD: u(q))
    }

    private static func exotic(_ s: String, _ name: String, _ price: Double) -> Instrument {
        Instrument(id: s, name: name, group: "Exotic pairs", pip: 0.0001,
                   contract: 100000, price: price, quoteUSD: 1 / price)
    }

    private static func other(_ s: String, _ name: String, _ group: String,
                              _ pip: Double, _ contract: Double, _ price: Double) -> Instrument {
        Instrument(id: s, name: name, group: group, pip: pip, contract: contract, price: price, quoteUSD: 1)
    }

    static let groups = ["Major pairs", "Minor pairs (crosses)", "Exotic pairs", "Gold and silver", "Oil, indices, crypto"]

    static let all: [Instrument] = {
        var a: [Instrument] = []
        for s in "EURUSD GBPUSD USDJPY USDCHF AUDUSD USDCAD NZDUSD".split(separator: " ") {
            a.append(fx(String(s), "Major pairs"))
        }
        let crosses = "EURGBP EURJPY EURCHF EURAUD EURCAD EURNZD GBPJPY GBPCHF GBPAUD GBPCAD GBPNZD AUDJPY AUDNZD AUDCAD AUDCHF CADJPY CADCHF CHFJPY NZDJPY NZDCAD NZDCHF"
        for s in crosses.split(separator: " ") { a.append(fx(String(s), "Minor pairs (crosses)")) }
        a.append(exotic("USDZAR", "US Dollar / South African Rand", 18))
        a.append(exotic("USDMXN", "US Dollar / Mexican Peso", 17.5))
        a.append(exotic("USDTRY", "US Dollar / Turkish Lira", 35))
        a.append(exotic("USDSEK", "US Dollar / Swedish Krona", 10.5))
        a.append(exotic("USDNOK", "US Dollar / Norwegian Krone", 10.8))
        a.append(exotic("USDSGD", "US Dollar / Singapore Dollar", 1.34))
        a.append(exotic("USDPLN", "US Dollar / Polish Zloty", 4.0))
        a.append(exotic("USDHKD", "US Dollar / Hong Kong Dollar", 7.8))
        a.append(exotic("USDCNH", "US Dollar / Offshore Yuan", 7.2))
        a.append(other("XAUUSD", "Gold (100 oz per lot)", "Gold and silver", 0.1, 100, 4000))
        a.append(other("XAGUSD", "Silver (5,000 oz per lot)", "Gold and silver", 0.01, 5000, 50))
        let g = "Oil, indices, crypto"
        a.append(other("USOIL", "US Crude Oil (1,000 bbl per lot)", g, 0.01, 1000, 60))
        a.append(other("US30", "Dow Jones 30", g, 1, 1, 47000))
        a.append(other("US500", "S&P 500", g, 1, 1, 6800))
        a.append(other("NAS100", "Nasdaq 100", g, 1, 1, 25000))
        a.append(other("BTCUSD", "Bitcoin", g, 1, 1, 90000))
        a.append(other("ETHUSD", "Ethereum", g, 1, 1, 3000))
        return a
    }()
}

enum CalcMath {
    static func parse(_ s: String) -> Double {
        Double(s.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)) ?? 0
    }
    static func money(_ v: Double) -> String { String(format: "$%.2f", v) }
    static func pipValue(_ i: Instrument, _ q2usd: Double) -> Double { i.pip * i.contract * q2usd }
    static func profit(_ pipValue: Double, _ lots: Double, _ pips: Double) -> Double { pipValue * lots * pips }
    static func margin(_ i: Instrument, _ lots: Double, _ price: Double, _ q2usd: Double, _ leverage: Double) -> Double {
        lots * i.contract * price * q2usd / max(leverage, 1)
    }
    static func riskMoney(_ balance: Double, _ pct: Double) -> Double { balance * pct / 100 }
    static func sizeLots(_ risk: Double, _ stop: Double, _ pipValue: Double) -> Double {
        let d = stop * pipValue
        return d > 0 ? risk / d : 0
    }
    static func unit(_ i: Instrument) -> String {
        i.group == "Oil, indices, crypto" && i.id != "USOIL" ? "points" : "pips"
    }
    static func priceText(_ i: Instrument) -> String {
        let p = i.price
        return p < 10 ? String(format: "%.4f", p) : p < 1000 ? String(format: "%.2f", p) : String(format: "%.0f", p)
    }
    static func quoteText(_ i: Instrument) -> String { String(format: "%.5f", i.quoteUSD) }
}
