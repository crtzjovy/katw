import SwiftUI

struct CalcView: View {
    @State private var sel: Instrument = Markets.all[0]
    @State private var price = CalcMath.priceText(Markets.all[0])
    @State private var q2usd = CalcMath.quoteText(Markets.all[0])
    @State private var pips = "20"
    @State private var lots = "0.10"
    @State private var leverage = "100"
    @State private var balance = "10000"
    @State private var riskPct = "1"
    @State private var stop = "20"

    private var unit: String { CalcMath.unit(sel) }
    private var pv: Double { CalcMath.pipValue(sel, CalcMath.parse(q2usd)) }

    var body: some View {
        NavigationStack {
            Form {
                Section("Instrument") {
                    Picker("Instrument", selection: $sel) {
                        ForEach(Markets.groups, id: \.self) { g in
                            Section(g) {
                                ForEach(Markets.all.filter { $0.group == g }) { i in
                                    Text(i.id).tag(i)
                                }
                            }
                        }
                    }
                    Text(sel.name).foregroundColor(Theme.muted)
                    field("Price (edit to the live price)", $price)
                    field("1 quote unit in USD", $q2usd)
                    Text("Starting prices are rough. Enter the current price and rate for accurate results. Check your broker's contract size.")
                        .font(.footnote).foregroundColor(Theme.muted)
                }
                Section("Profit or loss") {
                    field("Move in \(unit)", $pips)
                    field("Lots", $lots)
                    row("Value of 1 \(unit == "pips" ? "pip" : "point") per lot", CalcMath.money(pv))
                    row("Profit or loss", CalcMath.money(CalcMath.profit(pv, CalcMath.parse(lots), CalcMath.parse(pips))), bold: true)
                    row("Margin needed", CalcMath.money(CalcMath.margin(sel, CalcMath.parse(lots), CalcMath.parse(price), CalcMath.parse(q2usd), CalcMath.parse(leverage))))
                    field("Leverage 1:", $leverage)
                }
                Section("Position size from risk") {
                    field("Account balance ($)", $balance)
                    field("Risk per trade (%)", $riskPct)
                    field("Stop loss in \(unit)", $stop)
                    let risk = CalcMath.riskMoney(CalcMath.parse(balance), CalcMath.parse(riskPct))
                    row("Money at risk", CalcMath.money(risk))
                    row("Lot size", String(format: "%.2f", CalcMath.sizeLots(risk, CalcMath.parse(stop), pv)), bold: true)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle("Calculator")
            .onChange(of: sel) { newValue in
                price = CalcMath.priceText(newValue)
                q2usd = CalcMath.quoteText(newValue)
            }
        }
    }

    private func field(_ label: String, _ text: Binding<String>) -> some View {
        HStack {
            Text(label)
            Spacer()
            TextField("0", text: text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 130)
        }
    }

    private func row(_ label: String, _ value: String, bold: Bool = false) -> some View {
        HStack {
            Text(label)
            Spacer()
            Text(value)
                .font(bold ? .headline : .body)
                .foregroundColor(bold ? Theme.accent : .white)
        }
    }
}
