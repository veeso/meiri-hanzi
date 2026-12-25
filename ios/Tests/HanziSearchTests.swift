// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Meiri_Hanzi
import Testing

struct HanziSearchTests {
    @Test func classifiesCommittedText() {
        let cases: [(String, HanziSearch)] = [
            ("", .empty), (" \n\t", .empty), ("龘", .unknown("龘")),
            ("学 生", .invalid), ("。", .invalid), ("👩‍💻", .invalid),
            ("x", .noResults("x")), (" xyz ", .noResults("xyz")), ("xv", .noResults("xv")),
            ("ma ma", .invalid), ("ma3", .invalid), ("fēi1", .invalid), ("fêi", .invalid), ("māā", .noResults("māā")),
            ("学ma", .invalid), ("ma!", .invalid), ("zhuangx", .noResults("zhuangx")), (" 龘学 ", .noResults("龘学")),
            ("xuéshèng", .noResults("xuéshèng")), ("xuésheng", .noResults("xuésheng")),
            ("xue--sheng", .invalid),
        ]
        for (text, expected) in cases {
            #expect(HanziSearch(text, schedule: .shared) == expected)
        }
    }

    @Test func resolvesTheInjectedLessonWithoutAnySchedule() {
        let study = Lesson.Reading(pinyin: "xué", meanings: ["study"])
        let lesson = Lesson(character: "学", readings: [study, .init(pinyin: "xiáo", meanings: ["imitate"])],
                            words: [], sentence: nil)
        let catalog = Schedule(lessons: [lesson], collections: [:])
        #expect(HanziSearch("\n 学　", schedule: catalog) == .match(.init(character: "学", readings: [study])))
        #expect(HanziSearch("行", schedule: catalog) == .unknown("行"))
    }

    @Test func groupsOnlyMatchingReadingsInCatalogOrder() {
        let neutral = Lesson.Reading(pinyin: "ba", meanings: ["suggestion particle"])
        let bar = Lesson.Reading(pinyin: "bā", meanings: ["bar"])
        let eight = Lesson.Reading(pinyin: "bā", meanings: ["eight"])
        let white = Lesson.Reading(pinyin: "bái", meanings: ["white"])
        let catalog = Schedule(lessons: [
            Lesson(character: "吧", readings: [neutral, bar], words: [], sentence: nil),
            Lesson(character: "白", readings: [white], words: [], sentence: nil),
            Lesson(character: "八", readings: [eight], words: [], sentence: nil),
        ], collections: [:])
        #expect(HanziSearch(" BA\n", schedule: catalog) == .pinyin([
            .init(character: "吧", readings: [neutral, bar]),
            .init(character: "八", readings: [eight]),
        ]))
        // The neutral ba drops out once the query carries a tone.
        #expect(HanziSearch("bā", schedule: catalog) == .pinyin([
            .init(character: "吧", readings: [bar]),
            .init(character: "八", readings: [eight]),
        ]))
    }

    @Test func aToneMarkMatchesThatToneOnly() {
        // Capitals, and a tone mark typed as a separate combining character.
        for query in ["fēi", "FĒI", "fe\u{0304}i"] {
            guard case let .pinyin(hits) = HanziSearch(query, schedule: .shared) else {
                Issue.record("No hits for \(query)")
                continue
            }
            let characters = hits.map(\.character)
            #expect(characters.contains("飞") && characters.contains("非"))
            #expect(!characters.contains("肥")) // féi
            #expect(hits.allSatisfy { $0.readings.map(\.pinyin) == ["fēi"] })
        }
        for (query, found, missing) in [("nǚ", "女", "努"), ("nǔ", "努", "女"), ("háng", "行", "夯")] {
            guard case let .pinyin(hits) = HanziSearch(query, schedule: .shared) else {
                Issue.record("No hits for \(query)")
                continue
            }
            #expect(hits.contains { $0.character == found })
            #expect(!hits.contains { $0.character == missing })
        }
    }

    @Test func findsBundledReadingsBySound() throws {
        for (query, character, sound, meanings) in [
            ("ma", "妈", "mā", ["mom"]),
            ("ma", "马", "mǎ", ["horse"]),
            ("ma", "吗", "ma", ["question particle"]),
            ("xing", "行", "xíng", ["go", "okay"]),
            ("hang", "行", "háng", ["row", "profession"]),
            ("xue", "学", "xué", ["learn", "study"]),
            ("nu\u{0308}", "女", "nǚ", ["woman", "female"]),
            ("nv", "女", "nǚ", ["woman", "female"]),
            ("LV", "绿", "lǜ", ["green"]),
            ("zhuang", "装", "zhuāng", ["pack", "clothes"]),
        ] {
            guard case let .pinyin(hits) = HanziSearch(query, schedule: .shared) else {
                Issue.record("No hits for \(query)")
                continue
            }
            let rows = hits.filter { $0.character == character }
            #expect(rows.count == 1)
            let row = try #require(rows.first)
            #expect(row.readings.map(\.pinyin) == [sound])
            #expect(row.readings.map(\.meanings) == [meanings])
        }
        guard case let .pinyin(hits) = HanziSearch("nu", schedule: .shared) else {
            Issue.record("Expected nu matches")
            return
        }
        #expect(!hits.contains { $0.character == "女" })
    }

    @Test func findsStudentBySpellingAndReading() {
        let student = HanziSearch.Hit(character: "学生", readings: [
            .init(pinyin: "xuéshēng", meanings: ["student"]),
        ])
        #expect(HanziSearch(" 学生 ", schedule: .shared) == .match(student))
        for input in ["xuesheng", "xuéshēng"] {
            #expect(HanziSearch(input, schedule: .shared) == .pinyin([student]))
        }
    }

    @Test func findsCatalogWordForms() {
        for (query, spellings) in [
            ("lvxing", ["履行", "旅行"]), ("lǚxíng", ["履行", "旅行"]),
            ("yī ge", ["一个"]), ("yige", ["一个"]),
            ("shàng’àn", ["上岸"]), ("shangan", ["上岸"]),
            ("yīfān-fēngshùn", ["一帆风顺"]), ("yifanfengshun", ["一帆风顺"]),
        ] {
            guard case let .pinyin(rows) = HanziSearch(query, schedule: .shared) else {
                Issue.record("Missing word for \(query)")
                continue
            }
            #expect(rows.map(\.character) == spellings)
        }
        #expect(HanziSearch("luxing", schedule: .shared) == .noResults("luxing"))
    }

    @Test func combinesCharacterAndWordWithoutChangingCatalogOrder() {
        let reading = Lesson.Reading(pinyin: "jiě", meanings: ["untie"])
        let lesson = Lesson(character: "解", readings: [reading], words: [], sentence: nil)
        let word = WordLesson(chinese: "饥饿", pinyin: "jī'è", english: "hunger", hsk: nil, sentence: nil)
        let catalog = Schedule(lessons: [lesson], collections: [:], words: [word])
        #expect(HanziSearch("jie", schedule: catalog) == .pinyin([
            .init(character: "解", readings: [reading]),
            .init(character: "饥饿", readings: [.init(pinyin: "jī'è", meanings: ["hunger"])]),
        ]))
        #expect(HanziSearch("学生", schedule: catalog) == .noResults("学生"))
    }
}
