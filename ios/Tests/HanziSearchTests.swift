// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Meiri_Hanzi
import Testing

struct HanziSearchTests {
    @Test func classifiesCommittedText() {
        let cases: [(String, HanziSearch)] = [
            ("", .empty), (" \n\t", .empty), ("龘", .unknown("龘")),
            (" 学习 ", .invalid), ("学 生", .invalid), ("。", .invalid), ("👩‍💻", .invalid),
            ("x", .noResults("x")), (" xyz ", .noResults("xyz")), ("xv", .noResults("xv")),
            ("ma ma", .invalid), ("ma3", .invalid), ("fēi1", .invalid), ("fêi", .invalid), ("māā", .noResults("māā")),
            ("学ma", .invalid), ("ma!", .invalid), ("zhuangx", .invalid),
        ]
        for (text, expected) in cases {
            #expect(HanziSearch(text, schedule: .shared) == expected)
        }
    }

    @Test func resolvesTheInjectedLessonWithoutAnySchedule() {
        let lesson = Lesson(character: "学", readings: [
            .init(pinyin: "xué", meanings: ["study"]),
        ], words: [], sentence: nil)
        let catalog = Schedule(lessons: [lesson], collections: [:])
        #expect(HanziSearch("\n 学　", schedule: catalog) == .match(lesson))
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
}
