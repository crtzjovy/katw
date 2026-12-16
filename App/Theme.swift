import SwiftUI
import UIKit

enum Theme {
    static let bg = Color(red: 0.043, green: 0.067, blue: 0.098)
    static let panel = Color(red: 0.071, green: 0.106, blue: 0.153)
    static let panel2 = Color(red: 0.106, green: 0.153, blue: 0.212)
    static let line = Color(red: 0.141, green: 0.196, blue: 0.267)
    static let accent = Color(red: 0.180, green: 0.769, blue: 0.627)
    static let down = Color(red: 0.941, green: 0.392, blue: 0.416)
    static let warn = Color(red: 0.878, green: 0.647, blue: 0.231)
    static let muted = Color(red: 0.541, green: 0.608, blue: 0.690)
    static let bgUI = UIColor(red: 0.043, green: 0.067, blue: 0.098, alpha: 1)

    static func color(for direction: String) -> Color {
        direction == "BUY" ? accent : direction == "SELL" ? down : warn
    }
}

struct Card<Content: View>: View {
    let content: Content
    init(@ViewBuilder _ content: () -> Content) { self.content = content() }
    var body: some View {
        content
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.panel)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

struct AccentButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundColor(.black)
            .padding(.vertical, 10)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .background(Theme.accent.opacity(configuration.isPressed ? 0.7 : 1))
            .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

let riskNote = "Education only, not financial advice. Short-term trading is risky and most retail traders lose money. Nector never places trades."
