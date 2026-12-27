// SPDX-License-Identifier: MPL-2.0

@testable import MeiriHanziCore
import Testing

struct HanziSearchTests {
    @Test func resolvesTheInjectedLessonWithoutAnySchedule() {
        let study = Lesson.Reading(pinyin: "xué", meanings: ["study"])
        let lesson = Lesson(character: "学", readings: [study, .init(pinyin: "xiáo", meanings: ["imitate"])],
                            words: [], sentence: nil)
        let catalog = LessonCatalog(lessons: [lesson])
        #expect(HanziSearch("\n 学　", catalog: catalog) == .hanzi([.init(character: "学", readings: [study])]))
        #expect(HanziSearch("行", catalog: catalog) == .unknown("行"))
    }

    @Test func listsExactReadingsBeforePartialOnes() {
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
            .init(character: "白", readings: [white]),
        ]))
        // The neutral ba drops out once the query carries a tone.
        #expect(HanziSearch("bā", catalog: catalog) == .pinyin([
            .init(character: "吧", readings: [bar]),
            .init(character: "八", readings: [eight]),
        ]))
    }

    @Test func ranksExactWordsAndReadingsAboveEveryPartialMatch() {
        let white = Lesson.Reading(pinyin: "bái", meanings: ["white"])
        let hundred = Lesson.Reading(pinyin: "bǎi", meanings: ["hundred"])
        let eight = Lesson.Reading(pinyin: "bā", meanings: ["eight"])
        let fragrant = Lesson.Reading(pinyin: "xiāng", meanings: ["fragrant"])
        let dad = WordLesson(chinese: "爸爸", pinyin: "bàba", english: "dad", hsk: nil, sentence: nil)
        let city = WordLesson(chinese: "西安", pinyin: "xī'ān", english: "Xi'an", hsk: nil, sentence: nil)
        let cityHit = HanziSearch.Hit(character: "西安", readings: [.init(pinyin: "xī'ān", meanings: ["Xi'an"])])
        let catalog = LessonCatalog(lessons: [
            Lesson(character: "白", readings: [white], words: [], sentence: nil),
            Lesson(character: "伯", readings: [hundred, eight], words: [], sentence: nil),
            Lesson(character: "香", readings: [fragrant], words: [], sentence: nil),
        ], words: [dad, city])
        // One exact reading lifts the character, which keeps its longer reading in lesson order. Partial
        // characters come before partial words.
        #expect(HanziSearch("ba", catalog: catalog) == .pinyin([
            .init(character: "伯", readings: [hundred, eight]),
            .init(character: "白", readings: [white]),
            .init(character: "爸爸", readings: [.init(pinyin: "bàba", meanings: ["dad"])]),
        ]))
        #expect(HanziSearch("xian", catalog: catalog) == .pinyin([
            cityHit,
            .init(character: "香", readings: [fragrant]),
        ]))
        // A separator may be typed where the word prints it, here without tones, or left out, here with tones.
        #expect(HanziSearch("xi'", catalog: catalog) == .pinyin([cityHit]))
        #expect(HanziSearch("xīā", catalog: catalog) == .pinyin([cityHit]))
        // 西 has no lesson and starts a word.
        #expect(HanziSearch("西", catalog: catalog) == .hanzi([cityHit]))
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
