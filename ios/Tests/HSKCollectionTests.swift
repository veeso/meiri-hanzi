// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Meiri_Hanzi
@testable import MeiriHanziCore
import Testing

private final class HSKBundleMarker: NSObject {}

private func resource(_ name: String) throws -> Data {
    let bundle = Bundle(for: HSKBundleMarker.self)
    let url = try #require(bundle.url(forResource: name, withExtension: "json"))
    return try Data(contentsOf: url)
}

private struct LevelFile: Decodable {
    let levels: [String: String]
}

private func levels() throws -> [String: [String]] {
    try JSONDecoder().decode(LevelFile.self, from: resource("levels")).levels
        .mapValues { $0.map(String.init) }
}

private func hskLessons() throws -> [Lesson] {
    try LessonCheck.decodeCatalog(resource("hsk-catalog"))
}

struct HSKCollectionTests {
    @Test func sevenLevelsHaveTheirOfficialSizes() throws {
        let sizes = ["1": 246, "2": 125, "3": 284, "4": 441, "5": 431, "6": 413, "7-9": 1148]
        #expect(try levels().mapValues(\.count) == sizes)
    }

    @Test func eachCharacterHasOneLevel() throws {
        let all = try levels().values.flatMap { $0 }
        #expect(Set(all).count == all.count)
    }

    @Test func everyHSKCharacterHasExactlyOneLesson() throws {
        let hsk = try Set(levels().values.flatMap { $0 })
        let everyday = try Set(LessonCheck.decodeCatalog(resource("catalog")).map(\.character))
        let extra = try Set(hskLessons().map(\.character))
        #expect(hsk.subtracting(everyday).subtracting(extra).sorted() == [])
        #expect(extra.intersection(everyday).sorted() == [])
        #expect(extra.subtracting(hsk).sorted() == [])
    }

    @Test func hskOnlyLessonsAreShippable() throws {
        #expect(try LessonCheck.problems(in: hskLessons(), strokes: nil) == [])
    }

    @Test func hskOnlyMeaningsHaveNoDictionaryMarkup() throws {
        let markup = ["(", ")", "variant of", "surname", "cant."]
        let flagged = try hskLessons().filter { lesson in
            lesson.readings.flatMap(\.meanings).contains { meaning in
                markup.contains { meaning.lowercased().contains($0) }
            }
        }.map(\.character)
        #expect(flagged == [])
    }

    @Test func ngKeepsItsInterjectionReading() throws {
        #expect(try hskLessons().first { $0.character == "嗯" }?.pinyin == "ǹg")
    }
}
