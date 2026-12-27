// SPDX-License-Identifier: MPL-2.0

import Foundation

/// What the committed text in the Search field resolves to.
public enum HanziSearch: Equatable {
    case empty
    /// Anything other than Hanzi or pinyin.
    case invalid
    /// A single Hanzi without a lesson that starts no word.
    case unknown(String)
    /// The Hanzi or word spelled exactly, when there is one, then the words whose spelling starts with it.
    case hanzi([Hit])
    /// What is read exactly as the typed pinyin, then what starts with it. Each group lists characters and
    /// then words, in catalog order.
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

    /// Looks up Hanzi or pinyin once. Prepare an `Index` to look up repeatedly.
    init(_ input: String, catalog: LessonCatalog) {
        self = Index(catalog: catalog).search(input)
    }

    /// The whole catalog with its pinyin ready to compare, whatever the date or selected collections.
    public struct Index {
        private let catalog: LessonCatalog
        /// One list per lesson, in the order of its readings.
        private let characters: [[Keys]]
        private let words: [Keys]

        /// Prepares the pinyin of every lesson and word once.
        public init(catalog: LessonCatalog) {
            self.catalog = catalog
            characters = catalog.lessons.map { $0.readings.map { Keys($0.pinyin) } }
            words = catalog.words.map { Keys($0.pinyin) }
        }

        /// Looks up Hanzi or pinyin in the prepared catalog.
        public func search(_ input: String) -> HanziSearch {
            let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
            // Composed first, so ü typed as u plus a diaeresis is one letter. Pinyin has no v, which stands for ü
            // as on Chinese keyboards.
            let query = HanziSearch.folded(text.precomposedStringWithCanonicalMapping)
                .replacingOccurrences(of: "v", with: "ü")
            let toneless = Lesson.Reading.toneless(query).precomposedStringWithCanonicalMapping
            let letters = toneless.filter { !HanziSearch.separators.contains($0) }
            if text.isEmpty {
                return .empty
            } else if text.unicodeScalars.allSatisfy(\.properties.isIdeographic) {
                return hanzi(text)
            } else if !letters.isEmpty, letters.unicodeScalars.allSatisfy({ ("a" ... "z").contains($0) || $0 == "ü" }) {
                // A tone mark asks for those tones only. Without one, every tone matches.
                let isMarked = query != toneless
                // Separators must stand where the catalog puts them. Without any, the query matches joined syllables.
                let isSeparated = toneless != letters
                let hits = pinyin(query, isMarked: isMarked, isSeparated: isSeparated, letterCount: letters.count)
                if hits.isEmpty {
                    return isSeparated ? .invalid : .noResults(text)
                }
                return .pinyin(hits)
            }
            return .invalid
        }

        private func hanzi(_ text: String) -> HanziSearch {
            let isCharacter = text.unicodeScalars.count == 1
            var hits: [Hit] = []
            if isCharacter, let lesson = catalog.lesson(for: text) {
                hits.append(Hit(character: lesson.character, readings: Array(lesson.readings.prefix(1))))
            } else if !isCharacter, let word = catalog.word(for: text) {
                hits.append(.word(word))
            }
            hits += catalog.words.filter { $0.chinese != text && $0.chinese.hasPrefix(text) }.map(Hit.word)
            if hits.isEmpty {
                return isCharacter ? .unknown(text) : .noResults(text)
            }
            return .hanzi(hits)
        }

        private func pinyin(_ query: String, isMarked: Bool, isSeparated: Bool, letterCount: Int) -> [Hit] {
            var exact: [Hit] = []
            var partial: [Hit] = []
            if letterCount <= 6 { // zhuang is longest
                for (lesson, keys) in zip(catalog.lessons, characters) {
                    var readings: [Lesson.Reading] = []
                    var isExact = false
                    for (reading, key) in zip(lesson.readings, keys) {
                        let spelled = key.spelled(isMarked: isMarked, isSeparated: isSeparated)
                        if spelled == query {
                            isExact = true
                        } else if !spelled.hasPrefix(query) {
                            continue
                        }
                        readings.append(reading)
                    }
                    if readings.isEmpty { continue }
                    let hit = Hit(character: lesson.character, readings: readings)
                    if isExact { exact.append(hit) } else { partial.append(hit) }
                }
            }
            for (word, key) in zip(catalog.words, words) {
                let spelled = key.spelled(isMarked: isMarked, isSeparated: isSeparated)
                if spelled == query {
                    exact.append(.word(word))
                } else if spelled.hasPrefix(query) {
                    partial.append(.word(word))
                }
            }
            return exact + partial
        }
    }

    /// One reading as the queries it can start: with or without tone marks, and with the catalog's separators
    /// or joined.
    private struct Keys {
        private let marked: String
        private let toneless: String
        private let joinedMarked: String
        private let joinedToneless: String

        init(_ pinyin: String) {
            marked = HanziSearch.folded(pinyin)
            toneless = Lesson.Reading.toneless(marked).precomposedStringWithCanonicalMapping
            if marked.contains(where: HanziSearch.separators.contains) {
                joinedMarked = marked.filter { !HanziSearch.separators.contains($0) }
                joinedToneless = toneless.filter { !HanziSearch.separators.contains($0) }
            } else {
                joinedMarked = marked
                joinedToneless = toneless
            }
        }

        func spelled(isMarked: Bool, isSeparated: Bool) -> String {
            if isMarked {
                isSeparated ? marked : joinedMarked
            } else {
                isSeparated ? toneless : joinedToneless
            }
        }
    }

    /// Lowercase with straight apostrophes, as iOS may type a curly one.
    private static func folded(_ pinyin: String) -> String {
        pinyin.lowercased().replacingOccurrences(of: "’", with: "'")
    }
}
