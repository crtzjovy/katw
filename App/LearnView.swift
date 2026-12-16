import SwiftUI

struct LearnView: View {
    @EnvironmentObject var state: AppState
    @State private var mode = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("", selection: $mode) {
                    Text("Lessons").tag(0)
                    Text("Practical").tag(1)
                }
                .pickerStyle(.segmented)
                .padding()

                List {
                    if mode == 0 {
                        ForEach(AppData.lessons) { l in
                            NavigationLink(destination: LessonDetail(lesson: l)) {
                                HStack {
                                    Text(l.t)
                                    Spacer()
                                    if state.isDone(l.id) {
                                        Image(systemName: "checkmark.circle.fill").foregroundColor(Theme.accent)
                                    }
                                }
                            }
                        }
                    } else {
                        ForEach(AppData.practicals) { p in
                            NavigationLink(destination: PracticalDetail(p: p)) {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(p.t)
                                        Spacer()
                                        if state.isComplete(p) {
                                            Image(systemName: "checkmark.circle.fill").foregroundColor(Theme.accent)
                                        }
                                    }
                                    Text("\(p.level) · \(p.mins) min · \(p.tab)")
                                        .font(.caption).foregroundColor(Theme.muted)
                                }
                            }
                        }
                    }
                }
                .listStyle(.plain)
            }
            .background(Theme.bg)
            .navigationTitle("Learn")
        }
    }
}

struct LessonDetail: View {
    @EnvironmentObject var state: AppState
    let lesson: Lesson

    private var hasViewer: Bool {
        FileManager.default.fileExists(atPath: AppData.dataURL.appendingPathComponent("lesson_viewer.html").path)
    }

    var body: some View {
        VStack(spacing: 0) {
            if hasViewer {
                WebView(dataFile: "lesson_viewer.html", fragment: String(lesson.id))
            } else {
                ScrollView {
                    Text(lesson.c).padding()
                }
            }
            Button(state.isDone(lesson.id) ? "Marked as done (tap to undo)" : "Mark as done") {
                state.setDone(lesson.id, !state.isDone(lesson.id))
            }
            .buttonStyle(AccentButtonStyle())
            .padding()
        }
        .background(Theme.bg)
        .navigationTitle(lesson.t)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct PracticalDetail: View {
    @EnvironmentObject var state: AppState
    let p: Practical

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("\(p.level) · \(p.mins) min · \(p.tab) tab")
                    .font(.footnote).foregroundColor(Theme.muted)
                Card {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Goal").font(.headline)
                        Text(p.goal)
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Steps").font(.headline)
                        ForEach(Array(p.steps.enumerated()), id: \.offset) { i, s in
                            Text("\(i + 1). \(s)")
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Example").font(.headline)
                        Text(p.example)
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("I can do this").font(.headline)
                        ForEach(Array(p.checks.enumerated()), id: \.offset) { i, c in
                            let key = "\(p.id).\(i)"
                            Toggle(c, isOn: Binding(
                                get: { state.isChecked(key) },
                                set: { state.setChecked(key, $0) }))
                        }
                    }
                }
            }
            .padding()
        }
        .background(Theme.bg)
        .navigationTitle(p.t)
        .navigationBarTitleDisplayMode(.inline)
    }
}
