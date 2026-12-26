// SPDX-License-Identifier: MPL-2.0

import Foundation

public struct Lesson: Codable, Equatable {
    public struct Reading: Codable, Equatable {
        public let pinyin: String
        public let meanings: [String]
        public let audioOverride: String?

        public init(pinyin: String, meanings: [String], audioOverride: String? = nil) {
            self.pinyin = pinyin
            self.meanings = meanings
            self.audioOverride = audioOverride
        }

        /// The pinyin in lowercase without tone marks. The diaeresis stays, so nǚ never equals nu.
        var syllable: String { Self.toneless(pinyin) }

        static func toneless(_ pinyin: String) -> String {
            let toneMarks: Set<Unicode.Scalar> = ["\u{0304}", "\u{0301}", "\u{030C}", "\u{0300}"]
            let text = pinyin.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().decomposedStringWithCanonicalMapping
            return String(String.UnicodeScalarView(text.unicodeScalars.filter { !toneMarks.contains($0) }))
        }
    }

    /// A common word or an example sentence.
    public struct Example: Codable, Equatable {
        public let chinese: String
        public let pinyin: String
        public let english: String
    }

    public let character: String
    /// The primary reading comes first.
    public let readings: [Reading]
    public let words: [Example]
    public let sentence: Example?

    public var pinyin: String { readings.first?.pinyin ?? "" }
    public var gloss: String { readings.first?.meanings.joined(separator: "; ") ?? "" }
    /// The primary reading without tone marks, so sound-alike characters compare equal.
    var syllable: String { readings.first?.syllable ?? "" }

    public static let sample = Lesson(
        character: "想",
        readings: [Reading(pinyin: "xiǎng", meanings: ["think", "want to"])],
        words: [],
        sentence: nil
    )
}
