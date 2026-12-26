// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Meiri_Hanzi
@testable import MeiriHanziCore
import Testing

private final class ExampleBundleMarker: NSObject {}

private func resource(_ name: String) throws -> Data {
    let url = try #require(Bundle(for: ExampleBundleMarker.self).url(forResource: name, withExtension: "json"))
    return try Data(contentsOf: url)
}

struct ExampleBatchFile: Decodable {
    struct Batch: Decodable {
        let id: Int
        let characters: String
        let status: String
        let gaps: [String: String]
    }

    let batches: [Batch]
}

struct ExampleBatchTests {
    let batches: [ExampleBatchFile.Batch]
    let lessons: [String: Lesson]

    init() throws {
        batches = try JSONDecoder().decode(ExampleBatchFile.self, from: resource("batches")).batches
        let all = try LessonCheck.decodeCatalog(resource("catalog")) + LessonCheck.decodeCatalog(resource("hsk-catalog"))
        lessons = Dictionary(all.map { ($0.character, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// A drafted batch ships one to three distinct words, or a recorded gap, and a sentence for every lesson.
    @Test func draftedLessonsAreComplete() {
        var problems: [String] = []
        for batch in batches where batch.status != "pending" {
            for character in batch.characters.map(String.init) {
                guard let lesson = lessons[character] else {
                    problems.append("\(character): no lesson")
                    continue
                }
                if lesson.sentence == nil { problems.append("\(character): no sentence") }
                if lesson.words.count > 3 { problems.append("\(character): more than three words") }
                if Set(lesson.words.map(\.chinese)).count != lesson.words.count { problems.append("\(character): repeated word") }
                let gap = batch.gaps[character]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                if lesson.words.isEmpty, gap.isEmpty { problems.append("\(character): no words and no recorded gap") }
            }
        }
        #expect(problems == [])
    }

    @Test func noBatchIsPending() {
        #expect(batches.filter { $0.status == "pending" }.map(\.id) == [])
    }

    @Test func issueExamplesAreKept() throws {
        let xue = try #require(lessons["学"])
        #expect(xue.words.map(\.chinese) == ["学习", "学生", "学校"])
        #expect(xue.words.map(\.pinyin) == ["xuéxí", "xuésheng", "xuéxiào"])
        let xiang = try #require(lessons["想"])
        #expect(xiang.words.contains { $0.chinese == "想法" && $0.pinyin == "xiǎngfa" })
        #expect(xiang.sentence?.chinese == "我想去中国。")
    }
}
