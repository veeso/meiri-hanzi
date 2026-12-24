// SPDX-License-Identifier: MPL-2.0

import Foundation

/// What the committed text in the Search field resolves to.
enum HanziSearch: Equatable {
    case empty
    /// Anything other than a single Hanzi or one pinyin syllable.
    case invalid
    /// A single Hanzi without a lesson.
    case unknown(String)
    case match(Lesson)
    /// The characters with a reading that matches the typed syllable, in catalog order.
    case pinyin([Hit])
    /// A syllable, with or without its tone mark, that no reading matches.
    case noResults(String)

    /// A character and only its readings that match, in lesson order.
    struct Hit: Equatable {
        let character: String
        let readings: [Lesson.Reading]
    }

    /// Looks up a character or a pinyin syllable in the whole catalog, whatever the date or selected collections.
    init(_ input: String, schedule: Schedule) {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        // Composed first, so ü typed as u plus a diaeresis is one letter. Pinyin has no v, which stands for ü
        // as on Chinese keyboards.
        let query = text.precomposedStringWithCanonicalMapping.lowercased().replacingOccurrences(of: "v", with: "ü")
        let syllable = Lesson.Reading.toneless(query).precomposedStringWithCanonicalMapping
        // A tone mark asks for that tone only. Without one, every tone matches.
        let isMarked = query != syllable
        if text.isEmpty {
            self = .empty
        } else if text.unicodeScalars.count == 1, text.unicodeScalars.allSatisfy(\.properties.isIdeographic) {
            if let lesson = schedule.lesson(for: text) {
                self = .match(lesson)
            } else {
                self = .unknown(text)
            }
        } else if syllable.unicodeScalars.count <= 6, // zhuang, the longest bundled syllable
                  syllable.unicodeScalars.allSatisfy({ ("a" ... "z").contains($0) || $0 == "ü" })
        {
            let hits = schedule.lessons.compactMap { lesson -> Hit? in
                let readings = lesson.readings.filter { isMarked ? $0.pinyin.lowercased() == query : $0.syllable == query }
                return readings.isEmpty ? nil : Hit(character: lesson.character, readings: readings)
            }
            self = hits.isEmpty ? .noResults(text) : .pinyin(hits)
        } else {
            self = .invalid
        }
    }
}
