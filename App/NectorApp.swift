import SwiftUI

@main
struct NectorApp: App {
    @StateObject private var state = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(state)
                .preferredColorScheme(.dark)
        }
    }
}

struct RootView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        if state.currentID == nil {
            LoginView()
        } else {
            MainTabs()
                .id(state.currentID)
        }
    }
}

struct MainTabs: View {
    var body: some View {
        TabView {
            LearnView().tabItem { Label("Learn", systemImage: "book") }
            QuizView().tabItem { Label("Quiz", systemImage: "checkmark.seal") }
            CalcView().tabItem { Label("Calculator", systemImage: "plusminus") }
            TradeView().tabItem { Label("Trade", systemImage: "chart.xyaxis.line") }
            SignalsView().tabItem { Label("Signals", systemImage: "bubble.left.and.bubble.right") }
            OlympView().tabItem { Label("Olymp Trade", systemImage: "camera.viewfinder") }
            ProfileView().tabItem { Label("Profile", systemImage: "person.crop.circle") }
        }
        .tint(Theme.accent)
    }
}
