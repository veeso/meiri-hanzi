// SPDX-License-Identifier: MPL-2.0

@testable import MeiriHanziCore
import Testing

struct HanziSearchTests {
    @Test func resolvesTheInjectedLessonWithoutAnySchedule() {
        let study = Lesson.Reading(pinyin: "xué", meanings: ["study"])
        let lesson = Lesson(character: "学", readings: [study, .init(pinyin: "xiáo", meanings: ["imitate"])],
                            words: [], sentence: nil)
        let catalog = LessonCatalog(lessons: [lesson])
        #expect(HanziSearch("\n 学　", catalog: catalog) == .match(.init(character: "学", readings: [study])))
        #expect(HanziSearch("行", catalog: catalog) == .unknown("行"))
    }

    @Test func groupsOnlyMatchingReadingsInCatalogOrder() {
        let neutral = Lesson.Reading(pinyin: "ba", meanings: ["suggestion particle"])
        let bar = Lesson.Reading(pinyin: "bā", meanings: ["bar"])
        let eight = Lesson.Reading(pinyin: "bā", meanings: ["eight"])
        let white = Lesson.Reading(pinyin: "bái", meanings: ["white"])
        let catalog = LessonCatalog(lessons: [
            Lesson(character: "吧", readings: [neutral, bar], words: [], sentence: nil),
            Lesson(character: "白", readings: [white], words: [], sentence: nil),
            Lesson(character: "八", readings: [eight], words: [], sentence: nil),
        ])
        #expect(HanziSearch(" BA\n", catalog: catalog) == .pinyin([
            .init(character: "吧", readings: [neutral, bar]),
            .init(character: "八", readings: [eight]),
        ]))
        // The neutral ba drops out once the query carries a tone.
        #expect(HanziSearch("bā", catalog: catalog) == .pinyin([
            .init(character: "吧", readings: [bar]),
            .init(character: "八", readings: [eight]),
        ]))
    }

    @Test func combinesCharacterAndWordWithoutChangingCatalogOrder() {
        let reading = Lesson.Reading(pinyin: "jiě", meanings: ["untie"])
        let lesson = Lesson(character: "解", readings: [reading], words: [], sentence: nil)
        let word = WordLesson(chinese: "饥饿", pinyin: "jī'è", english: "hunger", hsk: nil, sentence: nil)
        let catalog = LessonCatalog(lessons: [lesson], words: [word])
        #expect(HanziSearch("jie", catalog: catalog) == .pinyin([
            .init(character: "解", readings: [reading]),
            .init(character: "饥饿", readings: [.init(pinyin: "jī'è", meanings: ["hunger"])]),
        ]))
        #expect(HanziSearch("学生", catalog: catalog) == .noResults("学生"))
    }
}
