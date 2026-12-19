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
    /// One ordered list of characters that applies from a local start date.
    struct Version: Codable, Equatable {
        /// A local Gregorian date written `YYYY-MM-DD`.
        let start: String
        let order: [String]

        /// The start of the local day, or `nil` when `start` is not a real date such as `2026-02-30`.
        func startDate(in calendar: Calendar) -> Date? {
            guard start.range(of: #"\A[0-9]{4}-[0-9]{2}-[0-9]{2}\z"#, options: .regularExpression) != nil else { return nil }
            let parts = start.split(separator: "-").compactMap { Int($0) }
            guard let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else { return nil }
            let day = calendar.dateComponents([.year, .month, .day], from: date)
            guard [day.year, day.month, day.day] == parts else { return nil }
            return calendar.startOfDay(for: date)
        }
    }

    static let shared = Schedule()
    static let defaultCollection = "everyday"
    /// The App Group that the app and the widget share.
    static let appGroup = "group.dev.veeso.meirihanzi"
    static let collectionKey = "collection"
    /// Saved collection store, shared with the widget; standard defaults when the group is unavailable.
    static let preferences = UserDefaults(suiteName: appGroup) ?? .standard
    /// Every collection a learner can choose, in menu order.
    static let collectionNames: [(id: String, name: String)] = [
        (defaultCollection, "Everyday Chinese"),
        ("hsk1", "HSK 3.0 Level 1"),
        ("hsk2", "HSK 3.0 Level 2"),
        ("hsk3", "HSK 3.0 Level 3"),
        ("hsk4", "HSK 3.0 Level 4"),
        ("hsk5", "HSK 3.0 Level 5"),
        ("hsk6", "HSK 3.0 Level 6"),
        ("hsk7-9", "HSK 3.0 Levels 7–9"),
    ]

    /// Every lesson, independent of the order in which collections show them.
    let lessons: [Lesson]
    /// Collection ID to its versions, oldest first.
    let collections: [String: [Version]]
    private let lessonsByCharacter: [String: Lesson]

    init(lessons: [Lesson], collections: [String: [Version]]) {
        self.lessons = lessons
        self.collections = collections
        lessonsByCharacter = Dictionary(lessons.map { ($0.character, $0) }, uniquingKeysWith: { first, _ in first })
    }

    init(bundle: Bundle = .main) {
        func decode<T: Decodable>(_ name: String, as type: T.Type) -> T? {
            bundle.url(forResource: name, withExtension: "json")
                .flatMap { try? Data(contentsOf: $0) }
                .flatMap { try? JSONDecoder().decode(type, from: $0) }
        }
        let catalog = decode("lessons", as: [Lesson].self) ?? []
        self.init(
            lessons: catalog.isEmpty ? [.sample] : catalog,
            collections: decode("schedules", as: [String: [Version]].self) ?? [:]
        )
    }

    /// The saved collection ID when it still ships, otherwise the default.
    func collection(saved id: String?) -> String {
        id.flatMap { collections[$0] == nil ? nil : $0 } ?? Schedule.defaultCollection
    }

    var savedCollection: String {
        collection(saved: Schedule.preferences.string(forKey: Schedule.collectionKey))
    }

    /// Use civil days in the local time zone, including on 23/25-hour days.
    /// Unknown collection IDs use the default collection.
    func days(from now: Date, offsets: [Int], collection: String = Schedule.defaultCollection, zone: TimeZone = .current) -> [DailyLesson] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let versions = (collections[collection] ?? collections[Schedule.defaultCollection] ?? []).compactMap { version -> (start: Date, order: [String])? in
            guard !version.order.isEmpty, let start = version.startDate(in: calendar) else { return nil }
            return (start: start, order: version.order)
        }
        let today = calendar.startOfDay(for: now)
        return offsets.compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
            let day = calendar.startOfDay(for: date)
            guard let version = versions.last(where: { $0.start <= day }) ?? versions.first,
                  // Count from noon to noon: a day that skips midnight starts at 01:00.
                  let from = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: version.start),
                  let to = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day),
                  let elapsed = calendar.dateComponents([.day], from: from, to: to).day
            else { return DailyLesson(date: day, lesson: .sample) }
            let index = (elapsed % version.order.count + version.order.count) % version.order.count
            return DailyLesson(date: day, lesson: lessonsByCharacter[version.order[index]] ?? .sample)
        }
    }

    func recent(at now: Date, collection: String = Schedule.defaultCollection, zone: TimeZone = .current) -> [DailyLesson] {
        days(from: now, offsets: (0 ..< 30).map { -$0 }, collection: collection, zone: zone)
    }

    func upcoming(at now: Date, collection: String = Schedule.defaultCollection, zone: TimeZone = .current) -> [DailyLesson] {
        days(from: now, offsets: Array(0 ... 7), collection: collection, zone: zone)
    }
}
