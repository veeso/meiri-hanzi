import Foundation

/// What the committed text in the Search field resolves to.
enum HanziSearch: Equatable {
    case empty
    /// Anything other than a single Hanzi.
    case invalid
    /// A single Hanzi without a lesson.
    case unknown(String)
    case match(Lesson)

    /// Looks the character up in the whole catalog, whatever the date or selected collections.
    init(_ input: String, schedule: Schedule) {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty {
            self = .empty
        } else if text.unicodeScalars.count != 1 || !text.unicodeScalars.allSatisfy(\.properties.isIdeographic) {
            self = .invalid
        } else if let lesson = schedule.lesson(for: text) {
            self = .match(lesson)
        } else {
            self = .unknown(text)
        }
    }
}
