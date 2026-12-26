// SPDX-License-Identifier: MPL-2.0

import Foundation

public struct DailyLesson: Identifiable {
    /// What a date teaches.
    public enum Content: Equatable {
        case hanzi(Lesson)
        case word(WordLesson)
    }

    public let date: Date
    public let content: Content
    /// The ID of the collection that supplied the lesson.
    let collection: String
    public var collectionName: String { Schedule.collectionName(collection) }
    public var id: Date { date }

    public init(date: Date, content: Content, collection: String = Schedule.defaultCollection) {
        self.date = date
        self.content = content
        self.collection = collection
    }

    /// The character or the whole word.
    public var spelling: String {
        switch content {
        case let .hanzi(lesson): lesson.character
        case let .word(word): word.chinese
        }
    }

    public var pinyin: String {
        switch content {
        case let .hanzi(lesson): lesson.pinyin
        case let .word(word): word.pinyin
        }
    }

    public var gloss: String {
        switch content {
        case let .hanzi(lesson): lesson.gloss
        case let .word(word): word.english
        }
    }
}
