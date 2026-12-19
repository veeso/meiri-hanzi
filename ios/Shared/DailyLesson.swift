import Foundation

struct Lesson: Codable, Equatable {
    struct Reading: Codable, Equatable {
        let pinyin: String
        let meanings: [String]
        let audioOverride: String?

        init(pinyin: String, meanings: [String], audioOverride: String? = nil) {
            self.pinyin = pinyin
            self.meanings = meanings
            self.audioOverride = audioOverride
        }
    }

    /// A common word or an example sentence.
    struct Example: Codable, Equatable {
        let chinese: String
        let pinyin: String
        let english: String
    }

    let character: String
    /// The primary reading comes first.
    let readings: [Reading]
    let words: [Example]
    let sentence: Example?

    var pinyin: String { readings.first?.pinyin ?? "" }
    var gloss: String { readings.first?.meanings.joined(separator: "; ") ?? "" }
    static let sample = Lesson(
        character: "想",
        readings: [Reading(pinyin: "xiǎng", meanings: ["think", "want to"])],
        words: [],
        sentence: nil
    )
}

struct DailyLesson: Identifiable {
    let date: Date
    let lesson: Lesson
    var id: Date { date }

    static let homeURL = URL(string: "meirihanzi://today")!
}

struct Schedule {
    static let shared = Schedule()
    let lessons: [Lesson]

    init(bundle: Bundle = .main) {
        guard let url = bundle.url(forResource: "lessons", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let entries = try? JSONDecoder().decode([Lesson].self, from: data),
              !entries.isEmpty
        else {
            lessons = [.sample]
            return
        }
        lessons = entries
    }

    /// Use civil days in the local time zone, including on 23/25-hour days.
    func days(from now: Date, offsets: [Int], zone: TimeZone = .current) -> [DailyLesson] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let epoch = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1))!
        let today = calendar.startOfDay(for: now)
        return offsets.compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: today),
                  let day = calendar.dateComponents([.day], from: epoch, to: date).day else { return nil }
            let index = (day % lessons.count + lessons.count) % lessons.count
            return DailyLesson(date: calendar.startOfDay(for: date), lesson: lessons[index])
        }
    }

    func recent(at now: Date, zone: TimeZone = .current) -> [DailyLesson] {
        days(from: now, offsets: (0 ..< 30).map { -$0 }, zone: zone)
    }

    func upcoming(at now: Date, zone: TimeZone = .current) -> [DailyLesson] {
        days(from: now, offsets: Array(0 ... 7), zone: zone)
    }
}
