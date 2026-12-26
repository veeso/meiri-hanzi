// SPDX-License-Identifier: MPL-2.0

/// The bundled lessons and words, looked up by spelling whatever the date or selection.
public struct LessonCatalog {
    public let lessons: [Lesson]
    /// Every whole-word lesson.
    public let words: [WordLesson]
    private let lessonsByCharacter: [String: Lesson]
    private let wordsBySpelling: [String: WordLesson]

    init(lessons: [Lesson], words: [WordLesson] = []) {
        self.lessons = lessons
        self.words = words
        lessonsByCharacter = Dictionary(lessons.map { ($0.character, $0) }, uniquingKeysWith: { first, _ in first })
        wordsBySpelling = Dictionary(words.map { ($0.chinese, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// The catalog lesson for `character`; `nil` when the catalog has none.
    public func lesson(for character: String) -> Lesson? {
        lessonsByCharacter[character]
    }

    /// The word catalog lesson spelled `spelling`; `nil` when the catalog has none.
    public func word(for spelling: String) -> WordLesson? {
        wordsBySpelling[spelling]
    }
}
