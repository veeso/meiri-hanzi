// SPDX-License-Identifier: MPL-2.0

/// A whole-word lesson from the bundled word catalog.
public struct WordLesson: Decodable, Equatable {
    public let chinese: String
    public let pinyin: String
    public let english: String
    /// The HSK level of the whole word, `nil` for Everyday Chinese.
    let hsk: String?
    /// The widget bundles summaries, which leave it out.
    public let sentence: Lesson.Example?

    public var collection: String { hsk.map { "hsk\($0)" } ?? Schedule.defaultCollection }
    /// One entry per position, so a repeated character appears twice.
    public var characters: [String] { chinese.map(String.init) }
}
