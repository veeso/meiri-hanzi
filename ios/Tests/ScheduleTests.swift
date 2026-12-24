// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Meiri_Hanzi
import Testing

private final class TestBundleMarker: NSObject {}

private func spoken(_ character: String, _ pinyin: String) -> Lesson {
    Lesson(character: character, readings: [Lesson.Reading(pinyin: pinyin, meanings: ["a"])], words: [], sentence: nil)
}

private func stub(_ character: String) -> Lesson {
    spoken(character, "a")
}

private let checkCatalog = [spoken("山", "shān"), spoken("买", "mǎi"), spoken("卖", "mài"), spoken("明", "míng"), spoken("名", "míng"), spoken("命", " mìng "), spoken("想", "xiǎng")]

private func testResource(_ name: String) throws -> Data {
    let url = try #require(Bundle(for: TestBundleMarker.self).url(forResource: name, withExtension: "json"))
    return try Data(contentsOf: url)
}

private let first = Schedule.Version(start: "2026-01-01", order: ["山", "水", "火"])
private let update = Schedule.Version(start: "2026-03-01", order: ["木", "火", "山", "土"])
private let fixture = Schedule(
    lessons: ["山", "水", "火", "木", "土"].map(stub),
    collections: ["everyday": [first, update], "hsk1": [Schedule.Version(start: "2026-06-01", order: ["土", "木"])]]
)

private let mixLessons = [spoken("山", "shān"), spoken("水", "shuǐ"), spoken("火", "huǒ"), spoken("木", "mù"), spoken("土", "tǔ"), spoken("日", "rì")]

private func mix(_ everyday: [String], _ hsk1: [String], hskStart: String = "2026-01-01", lessons: [Lesson] = mixLessons) -> Schedule {
    Schedule(lessons: lessons, collections: [
        "everyday": [Schedule.Version(start: "2026-01-01", order: everyday)],
        "hsk1": [Schedule.Version(start: hskStart, order: hsk1)],
    ])
}

struct ScheduleTests {
    let schedule = Schedule.shared
    let utc = TimeZone.gmt

    @Test func completeDeck() throws {
        let catalog = try #require(Bundle.main.url(forResource: "lessons", withExtension: "json"))
        let lessons = try LessonCheck.decodeCatalog(Data(contentsOf: catalog))
        #expect(lessons.count == 3269)
        #expect(schedule.lessons == lessons)
        let book = try #require(StrokeBook.shared)
        #expect(Set(book.strokes.keys) == Set(lessons.map(\.character)))
        #expect(Set(book.medians.keys) == Set(lessons.map(\.character)))
        #expect(LessonCheck.problems(in: lessons, strokes: book) == [])
        let schedules = try #require(Bundle.main.url(forResource: "schedules", withExtension: "json"))
        let collections = try JSONDecoder().decode([String: [Schedule.Version]].self, from: Data(contentsOf: schedules))
        #expect(LessonCheck.scheduleProblems(collections, catalog: lessons) == [])
        #expect(schedule.collections == collections)
        #expect(book.strokes(for: "想").count == 13)
        #expect(Bundle.main.url(forResource: "ARPHICPL", withExtension: "TXT") != nil)
        #expect(Bundle.main.url(forResource: "CC-BY-SA-4.0", withExtension: "txt") != nil)
        #expect(Bundle.main.url(forResource: "LICENSE-Unicode", withExtension: "txt") != nil)
        #expect(Bundle.main.url(forResource: "LICENSE-ofou-hsk", withExtension: "txt") != nil)
    }

    @Test func archiveAndRollover() throws {
        let epoch = try Date("2026-01-01T00:00:00Z", strategy: .iso8601)
        let order = try #require(schedule.collections[Schedule.defaultCollection]?.first?.order)
        let days = schedule.recent(at: epoch, includeWords: false, zone: utc)
        #expect(days.count == 30)
        #expect(Set(days.map { $0.spelling }).count == 30)
        #expect(days.first?.spelling == order.first)
        #expect(days[1].spelling == order.last)
        #expect(days.last?.date == epoch.addingTimeInterval(-29 * 86400))
        let cycles = schedule.days(from: epoch, offsets: Array(0 ..< 2 * order.count), includeWords: false, zone: utc).map(\.spelling)
        #expect(Array(cycles.prefix(order.count)) == order)
        #expect(Array(cycles.suffix(order.count)) == order)
    }

    @Test func bundledLessonsMatchTheDataCatalogs() throws {
        let data = try LessonCheck.decodeCatalog(testResource("catalog")) + LessonCheck.decodeCatalog(testResource("hsk-catalog"))
        #expect(Dictionary(uniqueKeysWithValues: schedule.lessons.map { ($0.character, $0) })
            == Dictionary(uniqueKeysWithValues: data.map { ($0.character, $0) }))
        #expect(schedule.lessons.prefix(3).map(\.character) == ["想", "山", "写"])
    }

    @Test func everyCollectionShipsItsWholeSet() throws {
        struct Levels: Decodable { let levels: [String: String] }
        let levels = try JSONDecoder().decode(Levels.self, from: testResource("levels")).levels
        var expected = try ["everyday": LessonCheck.decodeCatalog(testResource("catalog")).map(\.character)]
        for (level, characters) in levels { expected["hsk\(level)"] = characters.map(String.init) }
        #expect(Set(schedule.collections.keys) == Set(expected.keys))
        for (id, characters) in expected {
            let versions = try #require(schedule.collections[id])
            #expect(versions.map(\.start) == ["2026-01-01"])
            #expect(versions[0].order.count == characters.count)
            #expect(Set(versions[0].order) == Set(characters))
        }
    }

    @Test func bundledWordLessons() throws {
        let orders = schedule.wordOrders.compactMapValues { $0.first?.order }
        #expect(Set(orders.keys) == Set(schedule.collections.keys))
        #expect(Set(orders.values.flatMap { $0 }).count == 7297)
        for (id, spellings) in orders {
            for spelling in spellings {
                let word = try #require(schedule.word(for: spelling))
                #expect(word.collection == id)
                #expect(word.sentence != nil)
                #expect(word.characters.allSatisfy { schedule.lesson(for: $0) != nil })
            }
        }
        #expect(schedule.word(for: "妈妈")?.characters == ["妈", "妈"])
        #expect(schedule.word(for: "银行")?.collection == "hsk3")
        #expect(schedule.word(for: "蜗牛") == nil)
        #expect(schedule.lesson(for: "学生") == nil)
    }

    @Test func onlyBooleanFalseOptsOut() {
        #expect(Schedule.includeWordsInDailyLessonsKey == "includeWordsInDailyLessons")
        let values: [Any?] = [nil, true, "false", 0, NSNumber(value: 0), [false]]
        for value in values { #expect(Schedule.includeWords(saved: value)) }
        #expect(!Schedule.includeWords(saved: NSNumber(value: false)))
    }

    @Test func mixedWordCycleAndCutover() throws {
        let start = try Date("2026-01-01T12:00:00Z", strategy: .iso8601)
        let words = try ["吭声", "打滚", "学生"].map { name in
            try #require(schedule.word(for: name))
        }
        let source = mix(["山", "水"], ["水", "日"])
        let deck = Schedule(lessons: source.lessons, collections: source.collections,
                            words: words, wordOrders: [
                                "everyday": [.init(start: "2026-01-01", order: ["吭声", "打滚"]),
                                             .init(start: "2026-01-08", order: ["打滚", "吭声"])],
                                "hsk1": [.init(start: "2026-01-01", order: ["学生"])],
                            ])
        let ids = ["hsk1", "everyday", "hsk1"]
        let days = deck.days(from: start, offsets: Array(-1 ... 8), collections: ids,
                             includeWords: true, zone: utc)
        #expect(days.map(\.spelling) == ["打滚", "水", "吭声", "山", "学生",
                                         "日", "打滚", "水", "水", "打滚"])
        #expect(days[1].collection == "hsk1")
        #expect(days[4].collection == "hsk1")
        let off = deck.days(from: start, offsets: Array(-1 ... 8), collections: ids,
                            includeWords: false, zone: utc)
        #expect(off.map(\.spelling) == ["日", "水", "山", "日", "水",
                                        "山", "日", "水", "山", "日"])
        let missing = source.recent(at: start, collections: ids, includeWords: true, zone: utc)
        #expect(missing.first?.spelling == "水")
    }

    @Test func unequalDailyStreams() throws {
        let start = try Date("2026-01-01T12:00:00Z", strategy: .iso8601)
        let days = schedule.days(from: start, offsets: [-1, 0, 1, 2, 6025],
                                 includeWords: true, zone: utc)
        #expect(days.map(\.spelling) == ["喇叭花", "吭声", "猎", "扰攘", "吭声"])
        let hsk = schedule.days(from: start, offsets: [0, 1, 28], collections: ["hsk1"],
                                includeWords: true, zone: utc)
        #expect(hsk.map(\.spelling) == ["多", "汉字", "学生"])
    }

    @Test func updateStartsOnItsDateAndKeepsEarlierDates() throws {
        let now = try Date("2026-03-02T12:00:00Z", strategy: .iso8601)
        let days = fixture.recent(at: now, includeWords: false, zone: utc)
        #expect(days.count == 30)
        #expect(days.prefix(4).map(\.spelling) == ["火", "木", "水", "山"])
        let original = Schedule(lessons: fixture.lessons, collections: ["everyday": [first]])
        let cutover = try Date("2026-03-01T00:00:00Z", strategy: .iso8601)
        for day in days where day.date < cutover {
            #expect(day.content == original.days(from: day.date, offsets: [0], includeWords: false, zone: utc).first?.content)
        }
    }

    @Test(arguments: [("2026-02-28T15:59:59Z", "水"), ("2026-02-28T16:00:00Z", "木")])
    func updateStartsAtLocalMidnight(instant: String, expected: String) throws {
        let shanghai = try #require(TimeZone(identifier: "Asia/Shanghai"))
        let now = try Date(instant, strategy: .iso8601)
        #expect(fixture.recent(at: now, includeWords: false, zone: shanghai).first?.spelling == expected)
    }

    @Test func datesBeforeTheFirstVersionUseIt() throws {
        let june = try Date("2026-06-01T12:00:00Z", strategy: .iso8601)
        let hsk = fixture.recent(at: june, collections: ["hsk1"], includeWords: false, zone: utc)
        #expect(hsk.count == 30)
        #expect(hsk.prefix(3).map(\.spelling) == ["土", "木", "土"])
        let early = try Date("2025-12-30T12:00:00Z", strategy: .iso8601)
        #expect(fixture.recent(at: early, includeWords: false, zone: utc).first?.spelling == "水")
    }

    @Test(arguments: [
        ("America/Santiago", "2026-09-06", "2026-09-09T15:00:00Z"),
        ("America/Havana", "2026-03-08", "2026-03-11T16:00:00Z"),
    ])
    func versionStartingOnSkippedMidnightCountsWholeDays(zone: String, start: String, instant: String) throws {
        let local = try #require(TimeZone(identifier: zone))
        let schedule = Schedule(lessons: fixture.lessons, collections: ["everyday": [Schedule.Version(start: start, order: ["山", "水", "火", "木", "土"])]])
        let days = try schedule.recent(at: Date(instant, strategy: .iso8601), includeWords: false, zone: local)
        #expect(days.prefix(4).map(\.spelling) == ["木", "火", "水", "山"])
    }

    @Test(arguments: [
        ([first, Schedule.Version(start: "2026-02-30", order: ["木"])], stub("山")),
        ([first, Schedule.Version(start: "2026-03-01", order: [])], stub("山")),
        ([Schedule.Version(start: "2026-01-01", order: ["龘"])], Lesson.sample),
    ])
    func unusableEntriesFallBack(versions: [Schedule.Version], expected: Lesson) throws {
        let schedule = Schedule(lessons: fixture.lessons, collections: ["everyday": versions])
        let now = try Date("2026-03-02T12:00:00Z", strategy: .iso8601)
        #expect(schedule.recent(at: now, includeWords: false, zone: utc).first?.content == .hanzi(expected))
    }

    @Test func switchingCollectionsRecalculatesAndRestores() throws {
        let june = try Date("2026-06-01T12:00:00Z", strategy: .iso8601)
        let everyday = fixture.recent(at: june, includeWords: false, zone: utc)
        let hsk = fixture.recent(at: june, collections: ["hsk1"], includeWords: false, zone: utc)
        #expect(hsk.map(\.date) == everyday.map(\.date))
        #expect(everyday.first?.spelling == "木")
        #expect(hsk.first?.spelling == "土")
        #expect(fixture.recent(at: june, collections: ["everyday"], includeWords: false, zone: utc).map(\.content) == everyday.map(\.content))
        #expect(fixture.recent(at: june, collections: ["hsk7"], includeWords: false, zone: utc).map(\.content) == everyday.map(\.content))
    }

    @Test(arguments: [
        (String?.none, ["everyday"]),
        ("hsk1", ["hsk1"]),
        ("hsk2,everyday", ["everyday", "hsk2"]),
        ("hsk1,hsk7,hsk1", ["hsk1"]),
        ("hsk7", ["everyday"]),
        ("", ["everyday"]),
        (",", ["everyday"]),
    ])
    func savedSelectionKeepsShippedCollectionsInMenuOrder(saved: String?, expected: [String]) {
        #expect(schedule.selection(saved: saved) == expected)
    }

    @Test func mixedCollectionsInterleaveInProportion() throws {
        let start = try Date("2026-01-01T12:00:00Z", strategy: .iso8601)
        let days = mix(["山", "水", "火", "木"], ["土", "日"]).days(from: start, offsets: Array(0 ..< 7), collections: ["hsk1", "everyday"], includeWords: false, zone: utc)
        #expect(days.map(\.spelling) == ["山", "土", "水", "火", "日", "木", "山"])
        #expect(days.map(\.collection) == ["everyday", "hsk1", "everyday", "everyday", "hsk1", "everyday", "everyday"])
        #expect(days[1].collectionName == "HSK 1")
        let tied = mix(["山", "水"], ["土", "日"]).days(from: start, offsets: Array(0 ..< 4), collections: ["hsk1", "everyday"], includeWords: false, zone: utc)
        #expect(tied.map(\.spelling) == ["山", "土", "水", "日"], "Ties follow menu order")
    }

    @Test func mixingSkipsASoundAlikeNeighbor() throws {
        let lessons = mixLessons.map { $0.character == "水" ? spoken("水", "tù") : $0 }
        let start = try Date("2026-01-01T12:00:00Z", strategy: .iso8601)
        let days = mix(["山", "水", "火", "木"], ["土", "日"], lessons: lessons).days(from: start, offsets: Array(0 ..< 6), collections: ["everyday", "hsk1"], includeWords: false, zone: utc)
        #expect(days.map(\.spelling) == ["山", "土", "日", "水", "火", "木"])
    }

    @Test func aSharedCharacterBelongsToTheLaterCollection() throws {
        let start = try Date("2026-01-01T12:00:00Z", strategy: .iso8601)
        let days = mix(["山", "水", "火", "木"], ["水", "土"]).days(from: start, offsets: Array(0 ..< 6), collections: ["everyday", "hsk1"], includeWords: false, zone: utc)
        #expect(days.map(\.spelling) == ["山", "水", "火", "土", "木", "山"])
        #expect(days[1].collection == "hsk1")
    }

    @Test func mixesCountFromTheLatestStart() throws {
        let now = try Date("2026-01-03T12:00:00Z", strategy: .iso8601)
        let days = mix(["山", "水", "火", "木"], ["土", "日"], hskStart: "2026-01-03").days(from: now, offsets: [-1, 0, 1], collections: ["everyday", "hsk1"], includeWords: false, zone: utc)
        #expect(days.map(\.spelling) == ["木", "山", "土"])
    }

    @Test func everyShippedMixShowsEachCharacterOnceWithoutSoundAlikeNeighbors() throws {
        let ids = Schedule.collectionNames.map(\.id)
        let epoch = try Date("2026-01-01T12:00:00Z", strategy: .iso8601)
        let syllables = Dictionary(schedule.lessons.map { ($0.character, $0.syllable) }, uniquingKeysWith: { first, _ in first })
        let members = try Dictionary(uniqueKeysWithValues: ids.map { try ($0, Set(#require(schedule.collections[$0]?.first?.order))) })
        var problems: [String] = []
        for mask in 1 ..< (1 << ids.count) {
            let selection = ids.indices.filter { mask & (1 << $0) != 0 }.map { ids[$0] }
            let union = selection.reduce(into: Set<String>()) { $0.formUnion(members[$1] ?? []) }
            let cycle = schedule.days(from: epoch, offsets: Array(0 ... union.count), collections: selection, includeWords: false, zone: utc)
            let characters = cycle.map(\.spelling)
            if Set(characters.dropLast()) != union || Set(characters.dropLast()).count != union.count || characters.last != characters.first {
                problems.append("\(selection): cycle is not every character once")
            }
            for (a, b) in zip(characters, characters.dropFirst()) where syllables[a] == syllables[b] {
                problems.append("\(selection): \(a) and \(b) sound alike")
            }
            for day in cycle where day.collection != selection.last(where: { members[$0]?.contains(day.spelling) == true }) {
                problems.append("\(selection): \(day.spelling) labeled \(day.collection)")
            }
            if selection.count == 1, Array(characters.dropLast()) != schedule.collections[selection[0]]?.first?.order {
                problems.append("\(selection): single collection changed its order")
            }
        }
        #expect(problems == [])
    }

    @Test func collectionChoicesListEveryBundledCollectionInOrder() {
        #expect(Schedule.collectionNames.map(\.id) == ["everyday", "hsk1", "hsk2", "hsk3", "hsk4", "hsk5", "hsk6", "hsk7-9"])
        #expect(Schedule.collectionNames.map(\.name) == [
            "Everyday Chinese", "HSK 1", "HSK 2", "HSK 3",
            "HSK 4", "HSK 5", "HSK 6", "HSK 7–9",
        ])
        #expect(Set(Schedule.collectionNames.map(\.id)) == Set(schedule.collections.keys))
    }

    @Test(arguments: ["2026-03-08T06:59:59Z", "2026-11-01T05:59:59Z"])
    func widgetMatchesHomeAcrossDST(instant: String) throws {
        let plugIns = try #require(Bundle.main.builtInPlugInsURL)
        let widgetBundle = try #require(Bundle(url: plugIns.appending(path: "DailyWidget.appex")))
        let widgetSchedule = Schedule(bundle: widgetBundle)
        try #require(
            widgetSchedule.lessons == schedule.lessons && widgetSchedule.collections == schedule.collections
                && widgetSchedule.wordOrders == schedule.wordOrders,
            "Widget must load the same catalog and schedules as the app"
        )

        let time = try Date(instant, strategy: .iso8601)
        let zone = try #require(TimeZone(identifier: "America/New_York"))
        for selection in [[Schedule.defaultCollection], ["hsk1", "hsk2"]] {
            for enabled in [true, false] {
                let timeline = widgetSchedule.upcoming(at: time, collections: selection, includeWords: enabled, zone: zone)
                #expect(timeline.count == 8)
                #expect(timeline[1].date.timeIntervalSince(timeline[0].date) != 86400)
                for day in timeline {
                    let today = try #require(schedule.recent(at: day.date, collections: selection,
                                                             includeWords: enabled, zone: zone).first)
                    #expect(today.spelling == day.spelling)
                    #expect(today.collection == day.collection)
                    #expect(today.pinyin == day.pinyin)
                    #expect(today.gloss == day.gloss)
                    // The widget's word summaries leave out the sentence.
                    if case .hanzi = day.content { #expect(today.content == day.content) }
                    let before = schedule.recent(at: day.date.addingTimeInterval(-1), collections: selection,
                                                 includeWords: enabled, zone: zone)
                    #expect(before.first?.spelling != day.spelling)
                }
            }
        }
    }

    @Test func sameLocalDate() throws {
        let instant = try Date("2026-01-01T04:30:00Z", strategy: .iso8601)
        let west = try #require(TimeZone(identifier: "America/New_York"))
        let east = try #require(TimeZone(identifier: "Asia/Shanghai"))
        #expect(schedule.recent(at: instant, includeWords: false, zone: west).first?.spelling == schedule.collections[Schedule.defaultCollection]?.first?.order.last)
        #expect(schedule.recent(at: instant, includeWords: false, zone: east).first?.spelling == schedule.collections[Schedule.defaultCollection]?.first?.order.first)
    }

    @Test func missingCatalogUsesFallback() throws {
        let bundle = Bundle(for: TestBundleMarker.self)
        try #require(bundle.url(forResource: "lessons", withExtension: "json") == nil)
        let fallback = Schedule(bundle: bundle)
        #expect(fallback.lessons == [.sample])
        let days = fallback.recent(at: .now, includeWords: false)
        #expect(days.count == 30)
        #expect(days.allSatisfy { $0.content == .hanzi(.sample) })
    }

    @Test(arguments: [
        ([String: [Schedule.Version]](), ["everyday: missing default collection"]),
        (["everyday": []], ["everyday: no versions"]),
        (["everyday": [Schedule.Version(start: "2026-02-30", order: ["山"])]], ["everyday v1: start must be a YYYY-MM-DD date"]),
        (["everyday": [Schedule.Version(start: "2026-3-1", order: ["山"])]], ["everyday v1: start must be a YYYY-MM-DD date"]),
        (["everyday": [Schedule.Version(start: "2026-03-01", order: ["山"]), Schedule.Version(start: "2026-03-01", order: ["买"])]], ["everyday v2: must start after v1"]),
        (["everyday": [Schedule.Version(start: "2026-01-01", order: [])]], ["everyday v1: order is empty"]),
        (["everyday": [Schedule.Version(start: "2026-01-01", order: ["山", "买", "山", "明", "山", "名"])]], ["everyday v1: 山 appears more than once", "everyday v1: 山 appears more than once"]),
        (["everyday": [Schedule.Version(start: "2026-01-01", order: ["山", "龘"])]], ["everyday v1: 龘 has no lesson"]),
        (["everyday": [Schedule.Version(start: "2026-01-01", order: ["龘", "龘"])]], ["everyday v1: 龘 appears more than once", "everyday v1: 龘 has no lesson"]),
        (["everyday": [Schedule.Version(start: "2026-01-01", order: ["山", "龘", "买"]), Schedule.Version(start: "2026-01-03", order: ["想", "山"])]], ["everyday v1: 龘 has no lesson"]),
        (["everyday": [Schedule.Version(start: "2026-01-01", order: ["明", "名"])]], ["everyday v1: 明 and 名 sound alike next to each other"]),
        (["everyday": [Schedule.Version(start: "2026-01-01", order: ["山", "买", "卖"])]], ["everyday v1: 买 and 卖 sound alike next to each other"]),
        (["everyday": [Schedule.Version(start: "2026-01-01", order: ["明", "山", "名"])]], ["everyday v1: 名 and 明 sound alike next to each other"]),
        (["everyday": [Schedule.Version(start: "2026-01-01", order: ["山"])], "hsk1": [Schedule.Version(start: "2026-01-01", order: ["明", "名", "山"])]], ["hsk1 v1: 明 and 名 sound alike next to each other"]),
        (["everyday": [Schedule.Version(start: "2026-01-01", order: ["明", "山", "命"])]], ["everyday v1: 命 and 明 sound alike next to each other"]),
        (["everyday": [Schedule.Version(start: "2026-03-01", order: ["山"]), Schedule.Version(start: "bad", order: ["买"]), Schedule.Version(start: "2026-02-01", order: ["明"])]], ["everyday v2: start must be a YYYY-MM-DD date", "everyday v3: must start after v1"]),
        (["everyday": [Schedule.Version(start: "2026-01-01", order: ["山", "明", "买"]), Schedule.Version(start: "2026-03-01", order: ["明", "买", "山"])]], ["everyday v2: 明 also shows the day before v2 starts"]),
        (["everyday": [Schedule.Version(start: "2026-01-01", order: ["山", "明", "买"]), Schedule.Version(start: "2026-03-01", order: ["名", "买", "山"])]], ["everyday v2: 明 and 名 sound alike next to each other"]),
    ])
    func scheduleChecksFlag(collections: [String: [Schedule.Version]], expected: [String]) {
        #expect(LessonCheck.scheduleProblems(collections, catalog: checkCatalog) == expected)
    }
}
