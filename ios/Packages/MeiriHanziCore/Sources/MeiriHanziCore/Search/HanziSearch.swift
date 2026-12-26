// SPDX-License-Identifier: MPL-2.0

import Foundation

/// What the committed text in the Search field resolves to.
public enum HanziSearch: Equatable {
    case empty
    /// Anything other than Hanzi or pinyin.
    case invalid
    /// A single Hanzi without a lesson.
    case unknown(String)
    /// A Hanzi or a whole word, spelled exactly.
    case match(Hit)
    /// The characters and then the words that are read as the typed pinyin, each in catalog order.
    case pinyin([Hit])
    /// Hanzi or pinyin that no lesson matches.
    case noResults(String)

    /// A character and only its readings that match, in lesson order, or a word and its one reading.
    public struct Hit: Equatable {
        public let character: String
        public let readings: [Lesson.Reading]

        static func word(_ word: WordLesson) -> Hit {
            Hit(character: word.chinese, readings: [.init(pinyin: word.pinyin, meanings: [word.english])])
        }
    }

    /// What can stand between the syllables of a word's pinyin.
    private static let separators: Set<Character> = [" ", "-", "'"]

    /// Looks up Hanzi or pinyin in the whole catalog, whatever the date or selected collections.
    public init(_ input: String, catalog: LessonCatalog) {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        // Composed first, so ü typed as u plus a diaeresis is one letter. Pinyin has no v, which stands for ü
        // as on Chinese keyboards.
        let query = Self.folded(text.precomposedStringWithCanonicalMapping).replacingOccurrences(of: "v", with: "ü")
        let toneless = Lesson.Reading.toneless(query).precomposedStringWithCanonicalMapping
        let letters = toneless.filter { !Self.separators.contains($0) }
        if text.isEmpty {
            self = .empty
        } else if text.unicodeScalars.allSatisfy(\.properties.isIdeographic) {
            if text.unicodeScalars.count == 1 {
                if let lesson = catalog.lesson(for: text) {
                    self = .match(Hit(character: lesson.character, readings: Array(lesson.readings.prefix(1))))
                } else {
                    self = .unknown(text)
                }
            } else if let word = catalog.word(for: text) {
                self = .match(.word(word))
            } else {
                self = .noResults(text)
            }
        } else if !letters.isEmpty, letters.unicodeScalars.allSatisfy({ ("a" ... "z").contains($0) || $0 == "ü" }) {
            // A tone mark asks for those tones only. Without one, every tone matches.
            let isMarked = query != toneless
            // Separators must stand where the catalog puts them. Without any, the query matches joined syllables.
            let isSeparated = toneless != letters
            let characters = letters.count > 6 ? [] : catalog.lessons.compactMap { lesson -> Hit? in // zhuang is longest
                let readings = lesson.readings.filter { isMarked ? $0.pinyin.lowercased() == query : $0.syllable == query }
                return readings.isEmpty ? nil : Hit(character: lesson.character, readings: readings)
            }
            let words = catalog.words.filter { word in
                // Most words fail on length, which spares folding the whole catalog on every keystroke.
                guard word.pinyin.count(where: \.isLetter) == letters.count else { return false }
                var reading = Self.folded(word.pinyin)
                if !isMarked { reading = Lesson.Reading.toneless(reading) }
                if !isSeparated { reading.removeAll(where: Self.separators.contains) }
                return reading == query
            }
            let hits = characters + words.map(Hit.word)
            if hits.isEmpty {
                self = isSeparated ? .invalid : .noResults(text)
            } else {
                self = .pinyin(hits)
            }
        } else {
            self = .invalid
        }
    }

    /// Lowercase with straight apostrophes, as iOS may type a curly one.
    private static func folded(_ pinyin: String) -> String {
        pinyin.lowercased().replacingOccurrences(of: "’", with: "'")
    }
}
