import Foundation
import CommonCrypto

struct Trade: Codable, Identifiable {
    var id: String = UUID().uuidString
    var date: Date = Date()
    var source: String
    var direction: String      // BUY or SELL
    var result: String? = nil  // "Won", "Lost" or nil while open
}

struct Account: Codable, Identifiable {
    var id: String = UUID().uuidString
    var name: String
    var email: String
    var salt: String
    var hash: String
    var best: Int = 0
    var done: [Int] = []
    var checks: [String] = []
    var trades: [Trade] = []
}

/// The logged-in user and all progress. Everything is stored on this iPhone.
final class AppState: ObservableObject {
    @Published var accounts: [Account] = [] { didSet { save() } }
    @Published var currentID: String? {
        didSet { UserDefaults.standard.set(currentID, forKey: "nector.current") }
    }

    private var failures = 0
    private var blockedUntil = Date.distantPast
    private let storeKey = "nector.accounts.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: storeKey),
           let list = try? JSONDecoder().decode([Account].self, from: data) {
            accounts = list
        }
        let cur = UserDefaults.standard.string(forKey: "nector.current")
        if let cur = cur, accounts.contains(where: { $0.id == cur }) { currentID = cur }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(accounts) {
            UserDefaults.standard.set(data, forKey: storeKey)
        }
    }

    // MARK: passwords

    private static func randomSalt() -> String {
        (0..<16).map { _ in String(format: "%02x", UInt8.random(in: 0...255)) }.joined()
    }

    private static func hash(_ password: String, salt: String) -> String {
        let saltBytes = [UInt8](salt.utf8)
        var out = [UInt8](repeating: 0, count: 32)
        _ = CCKeyDerivationPBKDF(
            CCPBKDFAlgorithm(kCCPBKDF2),
            password, password.utf8.count,
            saltBytes, saltBytes.count,
            CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
            20000,
            &out, out.count)
        return out.map { String(format: "%02x", $0) }.joined()
    }

    // MARK: accounts

    /// Returns an error text, or nil when the account was created and logged in.
    func register(name: String, email: String, password: String) -> String? {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let e = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if n.isEmpty { return "Please enter your name." }
        if !e.contains("@") || !e.contains(".") { return "Please enter a valid email." }
        if password.count < 6 { return "The password needs at least 6 characters." }
        if accounts.contains(where: { $0.email == e }) { return "That email already has an account." }
        let salt = AppState.randomSalt()
        let acc = Account(name: n, email: e, salt: salt, hash: AppState.hash(password, salt: salt))
        accounts.append(acc)
        currentID = acc.id
        return nil
    }

    func login(email: String, password: String) -> String? {
        if Date() < blockedUntil {
            return "Too many wrong tries. Wait \(Int(blockedUntil.timeIntervalSinceNow) + 1) seconds."
        }
        let e = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard let acc = accounts.first(where: { $0.email == e }),
              AppState.hash(password, salt: acc.salt) == acc.hash else {
            failures += 1
            if failures >= 5 { failures = 0; blockedUntil = Date().addingTimeInterval(30) }
            return "Wrong email or password."
        }
        failures = 0
        currentID = acc.id
        return nil
    }

    func logout() { currentID = nil }

    func deleteAccount() {
        guard let id = currentID else { return }
        currentID = nil
        accounts.removeAll { $0.id == id }
    }

    // MARK: current user

    private var index: Int? { accounts.firstIndex(where: { $0.id == currentID }) }
    var me: Account? { index.map { accounts[$0] } }

    private func update(_ f: (inout Account) -> Void) {
        guard let i = index else { return }
        var a = accounts[i]
        f(&a)
        accounts[i] = a
    }

    // MARK: lessons, practical checks, quiz

    func isDone(_ lessonID: Int) -> Bool { me?.done.contains(lessonID) ?? false }

    func setDone(_ lessonID: Int, _ on: Bool) {
        update { a in
            a.done.removeAll { $0 == lessonID }
            if on { a.done.append(lessonID) }
        }
    }

    func isChecked(_ key: String) -> Bool { me?.checks.contains(key) ?? false }

    func setChecked(_ key: String, _ on: Bool) {
        update { a in
            a.checks.removeAll { $0 == key }
            if on { a.checks.append(key) }
        }
    }

    func isComplete(_ p: Practical) -> Bool {
        for i in 0..<p.checks.count where !isChecked("\(p.id).\(i)") { return false }
        return true
    }

    var practicalDone: Int { AppData.practicals.filter { isComplete($0) }.count }

    func setBest(_ pct: Int) {
        if pct > (me?.best ?? 0) { update { $0.best = pct } }
    }

    // MARK: trade history

    var trades: [Trade] { (me?.trades ?? []).sorted { $0.date > $1.date } }

    func addTrade(source: String, direction: String) {
        update { $0.trades.append(Trade(source: source, direction: direction)) }
    }

    func setResult(_ id: String, _ result: String?) {
        update { a in
            if let i = a.trades.firstIndex(where: { $0.id == id }) { a.trades[i].result = result }
        }
    }

    /// Marks the newest open trade as Won or Lost. Returns false when there is none.
    @discardableResult
    func closeLatest(_ result: String) -> Bool {
        guard let t = trades.first(where: { $0.result == nil }) else { return false }
        setResult(t.id, result)
        return true
    }

    func deleteTrade(_ id: String) {
        update { $0.trades.removeAll { $0.id == id } }
    }

    var counts: (won: Int, lost: Int, open: Int) {
        let t = me?.trades ?? []
        return (t.filter { $0.result == "Won" }.count,
                t.filter { $0.result == "Lost" }.count,
                t.filter { $0.result == nil }.count)
    }
}
