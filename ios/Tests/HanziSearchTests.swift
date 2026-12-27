// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Meiri_Hanzi
@testable import MeiriHanziCore
import Testing

struct HanziSearchTests {
    @Test func classifiesCommittedText() {
        let cases: [(String, HanziSearch)] = [
            ("", .empty), (" \n\t", .empty), ("龘", .unknown("龘")),
            ("学 生", .invalid), ("。", .invalid), ("👩‍💻", .invalid),
            (" xyz ", .noResults("xyz")), ("xv", .noResults("xv")),
            ("ma ma", .invalid), ("ma3", .invalid), ("fēi1", .invalid), ("fêi", .invalid), ("māā", .noResults("māā")),
            ("学ma", .invalid), ("ma!", .invalid), ("zhuangq", .noResults("zhuangq")), (" 龘学 ", .noResults("龘学")),
            ("xuéshèng", .noResults("xuéshèng")), ("xuésheng", .noResults("xuésheng")),
            ("xue--sheng", .invalid),
        ]
        for (text, expected) in cases {
            #expect(HanziSearch(text, catalog: Schedule.shared.catalog) == expected)
        }
    }

    @Test func aToneMarkMatchesThatToneOnly() {
        // Capitals, and a tone mark typed as a separate combining character.
        for query in ["fēi", "FĒI", "fe\u{0304}i"] {
            guard case let .pinyin(hits) = HanziSearch(query, catalog: Schedule.shared.catalog) else {
                Issue.record("No hits for \(query)")
                continue
            }
            let characters = hits.map(\.character)
            #expect(characters.contains("飞") && characters.contains("非"))
            #expect(!characters.contains("肥")) // féi
            #expect(hits.allSatisfy { hit in
                hit.readings.allSatisfy { $0.pinyin.lowercased().hasPrefix("fēi") }
            })
        }
        for (query, found, missing) in [("nǚ", "女", "努"), ("nǔ", "努", "女"), ("háng", "行", "夯")] {
            guard case let .pinyin(hits) = HanziSearch(query, catalog: Schedule.shared.catalog) else {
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
            guard case let .pinyin(hits) = HanziSearch(query, catalog: Schedule.shared.catalog) else {
                Issue.record("No hits for \(query)")
                continue
            }
            let rows = hits.filter { $0.character == character }
            #expect(rows.count == 1)
            let row = try #require(rows.first)
            #expect(row.readings.map(\.pinyin) == [sound])
            #expect(row.readings.map(\.meanings) == [meanings])
        }
        guard case let .pinyin(hits) = HanziSearch("nu", catalog: Schedule.shared.catalog) else {
            Issue.record("Expected nu matches")
            return
        }
        #expect(!hits.contains { $0.character == "女" })
    }

    @Test func findsStudentBySpellingAndReading() {
        let student = HanziSearch.Hit(character: "学生", readings: [
            .init(pinyin: "xuéshēng", meanings: ["student"]),
        ])
        #expect(HanziSearch(" 学生 ", catalog: Schedule.shared.catalog) == .hanzi([student]))
        for input in ["xuesheng", "xuéshēng"] {
            #expect(HanziSearch(input, catalog: Schedule.shared.catalog) == .pinyin([student]))
        }
    }

    @Test func findsCatalogWordForms() {
        for (query, spellings) in [
            ("lvxing", ["履行", "旅行"]), ("lǚxíng", ["履行", "旅行"]),
            ("yī ge", ["一个"]), ("yige", ["一个"]),
            ("shàng’àn", ["上岸"]), ("shangan", ["上岸", "山冈"]),
            ("yīfān-fēngshùn", ["一帆风顺"]), ("yifanfengshun", ["一帆风顺"]),
        ] {
            guard case let .pinyin(rows) = HanziSearch(query, catalog: Schedule.shared.catalog) else {
                Issue.record("Missing word for \(query)")
                continue
            }
            #expect(rows.map(\.character) == spellings)
        }
        #expect(HanziSearch("luxing", catalog: Schedule.shared.catalog) == .noResults("luxing"))
    }

    @Test func matchesOnlyPrefixesAndRanksExactWordsFirst() throws {
        let index = HanziSearch.Index(catalog: Schedule.shared.catalog)
        func rows(_ text: String) -> [String] {
            let result = index.search(text)
            guard case let .pinyin(hits) = result else {
                Issue.record("Expected pinyin for \(text)")
                return []
            }
            return hits.map(\.character)
        }
        #expect(rows("pingg") == ["苹果", "苹果汁", "苹果派", "评估"])
        #expect(rows("pínggu") == ["苹果", "苹果汁", "苹果派"])
        #expect(!rows("guo").contains("苹果"))
        #expect(!rows("hang").contains("上")) // shàng
        #expect(rows("shàng’").contains("上岸"))
        #expect(rows("zhōngg").contains("中国")) // Zhōngguó
        #expect(rows("tai'e").contains("胎儿")) // tāi’ér
        let jie = rows("jie")
        let exact = try #require(jie.firstIndex(of: "饥饿"))
        let partial = try #require(jie.firstIndex(of: "介意"))
        #expect(exact < partial)
    }
}
