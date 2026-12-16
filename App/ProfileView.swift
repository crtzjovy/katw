import SwiftUI

struct ProfileView: View {
    @EnvironmentObject var state: AppState
    @State private var tdKey = ""
    @State private var aiKey = ""
    @State private var savedMsg = ""
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 14) {
                        Text(String((state.me?.name ?? "N").prefix(1)).uppercased())
                            .font(.title.bold())
                            .foregroundColor(.black)
                            .frame(width: 52, height: 52)
                            .background(Theme.accent)
                            .clipShape(Circle())
                        VStack(alignment: .leading) {
                            Text(state.me?.name ?? "").font(.headline)
                            Text(state.me?.email ?? "").font(.footnote).foregroundColor(Theme.muted)
                        }
                    }
                }
                Section("Progress") {
                    LabeledContent("Lessons done", value: "\(state.me?.done.count ?? 0) / \(AppData.lessons.count)")
                    LabeledContent("Practical lessons done", value: "\(state.practicalDone) / \(AppData.practicals.count)")
                    LabeledContent("Best quiz score", value: "\(state.me?.best ?? 0)%")
                }
                Section {
                    SecureField(Keychain.twelveDataKey.isEmpty ? "Twelve Data key (twelvedata.com)" : "Twelve Data key saved - paste to replace", text: $tdKey)
                        .textInputAutocapitalization(.never).autocorrectionDisabled(true)
                    SecureField(Keychain.anthropicKey.isEmpty ? "Anthropic key (console.anthropic.com)" : "Anthropic key saved - paste to replace", text: $aiKey)
                        .textInputAutocapitalization(.never).autocorrectionDisabled(true)
                    Button("Save keys") {
                        if !tdKey.isEmpty { Keychain.twelveDataKey = tdKey }
                        if !aiKey.isEmpty { Keychain.anthropicKey = aiKey }
                        tdKey = ""; aiKey = ""
                        savedMsg = "Saved on this iPhone."
                    }
                    if !savedMsg.isEmpty { Text(savedMsg).font(.footnote).foregroundColor(Theme.accent) }
                } header: {
                    Text("Keys")
                } footer: {
                    Text("The Twelve Data key gives live 1-minute readings in the Signals tab. The Anthropic key powers the chat and chart pictures. Keys are kept in the iPhone keychain and are only sent to those two services.")
                }
                Section {
                    Button("Log out") { state.logout() }
                    Button("Delete this account", role: .destructive) { confirmDelete = true }
                } footer: {
                    Text(riskNote)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle("Profile")
            .alert("Delete this account?", isPresented: $confirmDelete) {
                Button("Delete", role: .destructive) { state.deleteAccount() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Your lessons progress, quiz score and trade history on this iPhone will be erased.")
            }
        }
    }
}
