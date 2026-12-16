import SwiftUI

struct LoginView: View {
    @EnvironmentObject var state: AppState
    @State private var creating = false
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var error = ""

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 18) {
                    Text("N")
                        .font(.system(size: 54, weight: .heavy))
                        .foregroundColor(Theme.accent)
                        .frame(width: 96, height: 96)
                        .background(Theme.panel)
                        .overlay(RoundedRectangle(cornerRadius: 24).stroke(Theme.accent, lineWidth: 2))
                        .clipShape(RoundedRectangle(cornerRadius: 24))
                        .padding(.top, 50)
                    Text("Nector").font(.largeTitle.bold())
                    Text("Forex study, practice and signals").foregroundColor(Theme.muted)

                    Card {
                        VStack(spacing: 12) {
                            if creating {
                                TextField("Name", text: $name)
                                    .textContentType(.name)
                            }
                            TextField("Email", text: $email)
                                .textContentType(.emailAddress)
                                .keyboardType(.emailAddress)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled(true)
                            SecureField("Password", text: $password)
                            if !error.isEmpty {
                                Text(error).foregroundColor(Theme.down).font(.footnote)
                            }
                            Button(creating ? "Create account" : "Log in") { submit() }
                                .buttonStyle(AccentButtonStyle())
                            Button(creating ? "I already have an account" : "New here? Create an account") {
                                creating.toggle()
                                error = ""
                            }
                            .font(.footnote)
                        }
                        .textFieldStyle(.roundedBorder)
                    }
                    Text(riskNote)
                        .font(.caption)
                        .foregroundColor(Theme.muted)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 8)
                }
                .padding(20)
            }
        }
    }

    private func submit() {
        let e: String? = creating
            ? state.register(name: name, email: email, password: password)
            : state.login(email: email, password: password)
        error = e ?? ""
        if e == nil { password = "" }
    }
}
