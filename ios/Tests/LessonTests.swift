// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Meiri_Hanzi
@testable import MeiriHanziCore
import Testing

private let xing = Lesson.Reading(pinyin: "xíng", meanings: ["go", "okay"])
private let hang = Lesson.Reading(pinyin: "háng", meanings: ["row", "profession"], audioOverride: "航")
private let bank = Lesson.Example(chinese: "银行", pinyin: "yínháng", english: "bank")
private let okay = Lesson.Example(chinese: "行吗？", pinyin: "Xíng ma?", english: "Okay?")

private func walk(
    _ character: String = "行",
    readings: [Lesson.Reading] = [xing, hang],
    words: [Lesson.Example] = [bank],
    sentence: Lesson.Example? = okay
) -> Lesson {
    Lesson(character: character, readings: readings, words: words, sentence: sentence)
}

struct LessonTests {
    @Test(arguments: [false, true])
    func decodesReadingsWordsAndSentence(reversed: Bool) throws {
        let readings = [
            #"{ "pinyin": "xíng", "meanings": ["go", "okay"] }"#,
            #"{ "pinyin": "háng", "meanings": ["row", "profession"], "audioOverride": "航" }"#,
        ]
        let words = [
            #"{ "chinese": "银行", "pinyin": "yínháng", "english": "bank" }"#,
            #"{ "chinese": "行人", "pinyin": "xíngrén", "english": "pedestrian" }"#,
        ]
        let json = """
        [
          {
            "character": "行",
            "readings": [\((reversed ? Array(readings.reversed()) : readings).joined(separator: ","))],
            "words": [\((reversed ? Array(words.reversed()) : words).joined(separator: ","))],
            "sentence": { "chinese": "行吗？", "pinyin": "Xíng ma?", "english": "Okay?" }
          },
          { "character": "山", "readings": [{ "pinyin": "shān", "meanings": ["mountain"] }], "words": [] }
        ]
        """
        let lessons = try JSONDecoder().decode([Lesson].self, from: Data(json.utf8))
        let pedestrian = Lesson.Example(chinese: "行人", pinyin: "xíngrén", english: "pedestrian")
        #expect(lessons[0].pinyin == (reversed ? "háng" : "xíng"))
        #expect(lessons[0].gloss == (reversed ? "row; profession" : "go; okay"))
        #expect(lessons[0].readings == (reversed ? [hang, xing] : [xing, hang]))
        #expect(lessons[0].words == (reversed ? [pedestrian, bank] : [bank, pedestrian]))
        #expect(lessons[0].sentence == okay)
        #expect(lessons[1].gloss == "mountain")
        #expect(lessons[1].sentence == nil)
    }

    @Test func audioOverrideSurvivesCatalogRoundTrip() throws {
        let json = """
        [
          { "pinyin": "xíng", "meanings": ["go"], "audioOverride": "xing.m4a" },
          { "pinyin": "háng", "meanings": ["row"] }
        ]
        """
        let readings = try JSONDecoder().decode([Lesson.Reading].self, from: Data(json.utf8))
        let encoded = try JSONEncoder().encode(readings)
        let objects = try #require(JSONSerialization.jsonObject(with: encoded) as? [[String: Any]])
        #expect(objects[0]["audioOverride"] as? String == "xing.m4a")
        #expect(objects[1]["audioOverride"] == nil)
    }

    @Test func lessonWithoutReadingsShowsEmptyGlance() {
        let lesson = Lesson(character: "山", readings: [], words: [], sentence: nil)
        #expect(lesson.pinyin.isEmpty)
        #expect(lesson.gloss.isEmpty)
    }

    @Test(arguments: [
        ("", "[0].words"),
        (#", "words": [{ "chinese": "银行", "pinyin": "yínháng" }]"#, "[0].words[0].english"),
        (#", "words": [], "sentence": { "chinese": "行吗？", "english": "Okay?" }"#, "[0].sentence.pinyin"),
        (#", "words": [{ "chinese": "银行", "pinyin": "yínháng", "english": 49 }]"#, "[0].words[0].english"),
        (#", "words": null"#, "[0].words"),
    ])
    func invalidFieldsReportTheirCatalogPath(fields: String, path: String) throws {
        let json = """
        [{ "character": "行", "readings": [{ "pinyin": "xíng", "meanings": ["go"] }]\(fields) }]
        """
        do {
            _ = try LessonCheck.decodeCatalog(Data(json.utf8))
            Issue.record("Expected a catalog error at lessons.json\(path)")
        } catch let error as LessonCheck.CatalogError {
            #expect(error.description.hasPrefix("lessons.json\(path):"))
        }
    }

    @Test func missingReadingsReportTheirCatalogPath() throws {
        let json = #"[{ "character": "行", "words": [] }]"#
        do {
            _ = try LessonCheck.decodeCatalog(Data(json.utf8))
            Issue.record("Expected a catalog error at lessons.json[0].readings")
        } catch let error as LessonCheck.CatalogError {
            #expect(error.description.hasPrefix("lessons.json[0].readings:"))
        }
    }

    @Test(arguments: [
        walk(),
        walk(words: [], sentence: nil),
        walk(readings: [Lesson.Reading(pinyin: "xíng", meanings: ["go"], audioOverride: "形"), hang]),
        walk(words: [Lesson.Example(chinese: "银行", pinyin: "yínháng", english: String(repeating: "a", count: 48))]),
        walk(words: [Lesson.Example(chinese: "银行", pinyin: "yínháng", english: "\t\(String(repeating: "a", count: 48)) ")]),
        walk(sentence: Lesson.Example(chinese: "在西安，行吗？", pinyin: "Zài Xī’ān, xi\u{301}ng ma?", english: String(repeating: "a", count: 49))),
        walk(sentence: Lesson.Example(chinese: "你说‘行’吗？", pinyin: "Nǐ shuō ‘xíng’ ma?", english: "Are you saying ‘okay’?")),
    ])
    func acceptedLessonsHaveNoProblems(lesson: Lesson) throws {
        let book = try #require(StrokeBook.shared)
        #expect(LessonCheck.problems(in: [lesson], strokes: book) == [])
    }

    @Test(arguments: [
        (String(repeating: "e\u{0301}", count: 24), [String]()),
        (String(repeating: "a", count: 25), ["行: reading 1 needs one or two distinct short meanings"]),
        ("\(String(repeating: "a", count: 24)) ", ["行: reading 1 needs one or two distinct short meanings"]),
        ("\(String(repeating: "a", count: 24))\u{00AD}", ["行: reading 1 needs one or two distinct short meanings"]),
    ])
    func readingMeaningLimitCountsOriginalGraphemes(meaning: String, expected: [String]) throws {
        let book = try #require(StrokeBook.shared)
        let reading = Lesson.Reading(pinyin: "xíng", meanings: [meaning])
        #expect(LessonCheck.problems(in: [walk(readings: [reading])], strokes: book) == expected)
    }

    @Test(arguments: [
        Lesson.Example(chinese: "你说\"行\"吗？", pinyin: "Nǐ shuō \"xíng\" ma?", english: "Are you saying ‘okay’?"),
        Lesson.Example(chinese: "你说'行'吗？", pinyin: "Nǐ shuō 'xíng' ma?", english: "Are you saying ‘okay’?"),
        Lesson.Example(chinese: "在（北京）行吗？", pinyin: "Zài (Běijīng) xíng ma?", english: "Is it okay in Beijing?"),
        Lesson.Example(chinese: "在（北京）行吗？", pinyin: "Zài （Běijīng） xíng ma?", english: "Is it okay in Beijing?"),
        Lesson.Example(chinese: "'西安'，行吗？", pinyin: "'Xī'ān', xíng ma?", english: "Xi’an, is that okay?"),
    ])
    func pinyinQuotesAndParenthesesAreSentenceOnly(sentence: Lesson.Example) throws {
        let book = try #require(StrokeBook.shared)
        #expect(LessonCheck.problems(in: [walk(sentence: sentence)], strokes: book) == [])

        let pinyin = sentence.pinyin.replacing("?", with: "")
        let reading = Lesson.Reading(pinyin: pinyin, meanings: ["go"])
        let word = Lesson.Example(chinese: "银行", pinyin: pinyin, english: "bank")
        #expect(LessonCheck.problems(in: [walk(readings: [reading], words: [word])], strokes: book) == [
            "行: reading 1 has invalid pinyin notation", "行: word 1 is incomplete",
        ])
    }

    @Test(arguments: ["\u{200D}", "\u{00AD}", " \t\u{200D}\u{00AD}\n", "\u{0000}", "\u{0007}"])
    func invisibleMeaningsAndTranslationsAreBlank(english: String) throws {
        let book = try #require(StrokeBook.shared)
        let reading = Lesson.Reading(pinyin: "xíng", meanings: [english])
        let word = Lesson.Example(chinese: "银行", pinyin: "yínháng", english: english)
        let sentence = Lesson.Example(chinese: "行吗？", pinyin: "Xíng ma?", english: english)
        #expect(LessonCheck.problems(in: [walk(readings: [reading], words: [word], sentence: sentence)], strokes: book) == [
            "行: reading 1 needs one or two distinct short meanings", "行: word 1 is incomplete", "行: sentence is incomplete",
        ])
    }

    @Test func visibleTextWithDefaultIgnorablesIsAccepted() throws {
        let book = try #require(StrokeBook.shared)
        let reading = Lesson.Reading(pinyin: "xíng", meanings: ["goo\u{00AD}d"])
        let word = Lesson.Example(chinese: "银行", pinyin: "yínháng", english: "ba\u{00AD}nk")
        let sentence = Lesson.Example(chinese: "行吗？", pinyin: "Xíng ma?", english: "O\u{00AD}kay?")
        let lesson = walk(readings: [reading], words: [word], sentence: sentence)
        #expect(LessonCheck.problems(in: [lesson], strokes: book) == [])
        #expect(lesson.gloss == "goo\u{00AD}d")
    }

    @Test(arguments: ["xuésheng", "fǎngǎn", "liúshuǐ", "nǚ'ér", "nǚ’ér", "nǐ-hǎo", "huār", "ńg", "ê\u{030c}"])
    func legalPinyinSpellingsAreAccepted(pinyin: String) throws {
        let book = try #require(StrokeBook.shared)
        let word = Lesson.Example(chinese: "银行", pinyin: pinyin, english: "bank")
        #expect(LessonCheck.problems(in: [walk(words: [word])], strokes: book) == [])
    }

    @Test(arguments: ["xyz", "hǎó", "gǔo", "yín'háng", "yín’háng"])
    func impossiblePinyinSpellingsAreRejected(pinyin: String) throws {
        let book = try #require(StrokeBook.shared)
        let reading = Lesson.Reading(pinyin: pinyin, meanings: ["go"])
        let word = Lesson.Example(chinese: "银行", pinyin: pinyin, english: "bank")
        let sentence = Lesson.Example(chinese: "行吗？", pinyin: "\(pinyin)?", english: "Okay?")
        let lesson = walk(readings: [reading], words: [word], sentence: sentence)
        #expect(LessonCheck.problems(in: [lesson], strokes: book) == [
            "行: reading 1 has invalid pinyin notation", "行: word 1 is incomplete", "行: sentence is incomplete",
        ])
    }

    @Test func neutralOnlyPinyinIsAccepted() {
        let lesson = Lesson(
            character: "吗",
            readings: [Lesson.Reading(pinyin: "ma", meanings: ["question particle"])],
            words: [Lesson.Example(chinese: "吗", pinyin: "ma", english: "question particle")],
            sentence: Lesson.Example(chinese: "吗？", pinyin: "Ma?", english: "Question particle?")
        )
        let book = StrokeBook(notice: "", strokes: ["吗": ["M 0 0 L 100 0 L 100 100 L 0 100 Z"]], medians: ["吗": [[[10, 50], [90, 50]]]])
        #expect(LessonCheck.problems(in: [lesson], strokes: book) == [])
    }

    @Test(arguments: ["TODO行", "银 行", "银行？"])
    func wordSpellingMustBeHanzi(chinese: String) throws {
        let book = try #require(StrokeBook.shared)
        let word = Lesson.Example(chinese: chinese, pinyin: "yínháng", english: "bank")
        #expect(LessonCheck.problems(in: [walk(words: [word])], strokes: book) == ["行: word 1 spelling must contain only Hanzi"])
    }

    @Test(arguments: [
        (walk(readings: []), ["行: missing readings"]),
        (walk(readings: [Lesson.Reading(pinyin: "xing2", meanings: ["go"])]), ["行: reading 1 has invalid pinyin notation"]),
        (walk(readings: [Lesson.Reading(pinyin: "??", meanings: ["go"])]), ["行: reading 1 has invalid pinyin notation"]),
        (walk(readings: [Lesson.Reading(pinyin: " \n", meanings: ["go"])]), ["行: reading 1 has invalid pinyin notation"]),
        (walk(readings: [Lesson.Reading(pinyin: "xí-ng-", meanings: ["go"])]), ["行: reading 1 has invalid pinyin notation"]),
        (walk(readings: [xing, Lesson.Reading(pinyin: "háng", meanings: ["row", "line", "trade"], audioOverride: "航")]), ["行: reading 2 needs one or two distinct short meanings"]),
        (walk(readings: [xing, Lesson.Reading(pinyin: "háng", meanings: ["row", " Row "], audioOverride: "航")]), ["行: reading 2 needs one or two distinct short meanings"]),
        (walk(readings: [xing, Lesson.Reading(pinyin: "háng", meanings: ["row", "ro\u{00AD}w"], audioOverride: "航")]), ["行: reading 2 needs one or two distinct short meanings"]),
        (walk(readings: [xing, Lesson.Reading(pinyin: "háng", meanings: ["row", "\u{2060} ROW "], audioOverride: "航")]), ["行: reading 2 needs one or two distinct short meanings"]),
        (walk(readings: [xing, Lesson.Reading(pinyin: "háng", meanings: ["row"])]), ["行: reading 2 needs an audio override"]),
        (walk(readings: [Lesson.Reading(pinyin: "xíng", meanings: ["go"], audioOverride: "xing.m4a"), hang]), ["行: reading 1 audio override must contain only Hanzi"]),
        (walk(readings: [xing, Lesson.Reading(pinyin: "háng", meanings: ["row"], audioOverride: " ")]), ["行: reading 2 audio override must contain only Hanzi"]),
        (walk(readings: [Lesson.Reading(pinyin: "xíng", meanings: [])]), ["行: reading 1 needs one or two distinct short meanings"]),
        (walk(readings: [Lesson.Reading(pinyin: "xíng", meanings: ["go", " "])]), ["行: reading 1 needs one or two distinct short meanings"]),
        (walk(words: [bank, Lesson.Example(chinese: "行人", pinyin: "", english: "pedestrian")]), ["行: word 2 is incomplete"]),
        (walk(words: [Lesson.Example(chinese: "银行", pinyin: "yínháng２", english: "bank")]), ["行: word 1 is incomplete"]),
        (walk(words: [Lesson.Example(chinese: "银行", pinyin: "yí\u{0300}nháng", english: "bank")]), ["行: word 1 is incomplete"]),
        (walk(words: [Lesson.Example(chinese: "银行", pinyin: "yínháng", english: String(repeating: "a", count: 49))]), ["行: word 1 meaning must be at most 48 characters"]),
        (walk(words: [bank, Lesson.Example(chinese: "走路", pinyin: "zǒulù", english: "walk")]), ["行: word 2 does not contain 行"]),
        (walk(sentence: Lesson.Example(chinese: "行吗？", pinyin: "Xíng ma?", english: "")), ["行: sentence is incomplete"]),
        (walk(sentence: Lesson.Example(chinese: "行吗？", pinyin: "Xíng @ma?", english: "Okay?")), ["行: sentence is incomplete"]),
        (walk(sentence: Lesson.Example(chinese: "行吗？", pinyin: "'（？）'", english: "Okay?")), ["行: sentence is incomplete"]),
        (walk(sentence: Lesson.Example(chinese: "我们走吧。", pinyin: "Wǒmen zǒu ba.", english: "Let's go.")), ["行: sentence does not contain 行"]),
        (walk("A", words: [], sentence: nil), ["A: character must be a single Hanzi", "A: stroke data is missing or broken"]),
        (walk("行行", words: [], sentence: nil), ["行行: character must be a single Hanzi", "行行: stroke data is missing or broken"]),
        (walk("龘", words: [], sentence: nil), ["龘: stroke data is missing or broken"]),
    ])
    func contentChecksFlag(lesson: Lesson, expected: [String]) throws {
        let book = try #require(StrokeBook.shared)
        #expect(LessonCheck.problems(in: [lesson], strokes: book) == expected)
    }

    @Test func duplicatesAreFlaggedPerExtraCopy() throws {
        let book = try #require(StrokeBook.shared)
        #expect(LessonCheck.problems(in: [walk(), walk(), walk()], strokes: book) == ["行: duplicate character", "行: duplicate character"])
    }

    @Test func brokenStrokeDataIsFlagged() {
        let book = StrokeBook(notice: "", strokes: ["行": ["M 0 0 X 1 1"]], medians: ["行": [[[0, 0], [1, 1]]]])
        #expect(LessonCheck.problems(in: [walk()], strokes: book) == ["行: stroke data is missing or broken"])
    }
}
