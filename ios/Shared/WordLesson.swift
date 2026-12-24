// SPDX-License-Identifier: MPL-2.0

/// A whole-word lesson from the bundled word catalog.
struct WordLesson: Decodable, Equatable {
    let chinese: String
    let pinyin: String
    let english: String
    /// The HSK level of the whole word, `nil` for Everyday Chinese.
    let hsk: String?
    /// The widget bundles summaries, which leave it out.
    let sentence: Lesson.Example?

    var collection: String { hsk.map { "hsk\($0)" } ?? Schedule.defaultCollection }
    /// One entry per position, so a repeated character appears twice.
    var characters: [String] { chinese.map(String.init) }
}
