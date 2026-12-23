import Foundation
@testable import Meiri_Hanzi
import Testing

struct HanziSearchTests {
    @Test func classifiesCommittedText() {
        let cases: [(String, HanziSearch)] = [
            ("", .empty), (" \n\t", .empty), ("龘", .unknown("龘")),
            (" 学习 ", .invalid), ("学 生", .invalid), ("xue", .invalid),
            ("x", .invalid), ("。", .invalid), ("👩‍💻", .invalid),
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
}
