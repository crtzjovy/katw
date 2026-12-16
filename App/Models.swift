import Foundation

struct Lesson: Codable, Identifiable {
    let id: Int
    let t: String
    let c: String
}

struct Question: Codable, Identifiable {
    let id: Int
    let l: Int
    let q: String
    let o: [String]
    let a: Int
}

struct Practical: Codable, Identifiable {
    let id: Int
    let t: String
    let level: String
    let mins: Int
    let tab: String
    let goal: String
    let steps: [String]
    let example: String
    let checks: [String]
}

enum AppData {
    static var dataURL: URL {
        Bundle.main.resourceURL!.appendingPathComponent("Data")
    }

    private static func load<T: Decodable>(_ name: String) -> [T] {
        let url = dataURL.appendingPathComponent(name + ".json")
        guard let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([T].self, from: data) else { return [] }
        return list
    }

    static let lessons: [Lesson] = load("lessons")
    static let questions: [Question] = load("questions")
    static let practicals: [Practical] = load("practical")
}
