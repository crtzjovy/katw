import SwiftUI

struct QuizView: View {
    @EnvironmentObject var state: AppState
    @State private var questions: [Question] = AppData.questions.shuffled()
    @State private var index = 0
    @State private var picked: Int? = nil
    @State private var score = 0
    @State private var finished = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if questions.isEmpty {
                        Text("No questions found.")
                    } else if finished {
                        resultView
                    } else {
                        questionView(questions[index])
                    }
                }
                .padding()
            }
            .background(Theme.bg)
            .navigationTitle("Quiz")
        }
    }

    private var resultView: some View {
        let pct = Int((Double(score) / Double(questions.count) * 100).rounded())
        return VStack(spacing: 14) {
            Text("\(score) / \(questions.count)").font(.system(size: 48, weight: .bold)).foregroundColor(Theme.accent)
            Text("\(pct)%").font(.title2)
            Text("Best score: \(max(state.me?.best ?? 0, pct))%").foregroundColor(Theme.muted)
            Button("Try again") { restart() }.buttonStyle(AccentButtonStyle())
        }
        .frame(maxWidth: .infinity)
        .onAppear { state.setBest(pct) }
    }

    private func questionView(_ q: Question) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Question \(index + 1) of \(questions.count)  ·  Best \(state.me?.best ?? 0)%")
                .font(.footnote).foregroundColor(Theme.muted)
            Text(q.q).font(.title3.bold())
            ForEach(Array(q.o.enumerated()), id: \.offset) { i, text in
                Button {
                    if picked == nil {
                        picked = i
                        if i == q.a { score += 1 }
                    }
                } label: {
                    HStack {
                        Text(text).multilineTextAlignment(.leading)
                        Spacer()
                        if let p = picked {
                            if i == q.a { Image(systemName: "checkmark.circle.fill") }
                            else if i == p { Image(systemName: "xmark.circle.fill") }
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity)
                    .background(background(for: i, q))
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }
            if picked != nil {
                Button(index + 1 < questions.count ? "Next" : "Finish") {
                    if index + 1 < questions.count { index += 1; picked = nil } else { finished = true }
                }
                .buttonStyle(AccentButtonStyle())
            }
        }
    }

    private func background(for i: Int, _ q: Question) -> Color {
        guard let p = picked else { return Theme.panel2 }
        if i == q.a { return Theme.accent.opacity(0.45) }
        if i == p { return Theme.down.opacity(0.45) }
        return Theme.panel2
    }

    private func restart() {
        questions = AppData.questions.shuffled()
        index = 0; picked = nil; score = 0; finished = false
    }
}
