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
    }

    @Test func archiveAndRollover() throws {
        let epoch = try Date("2026-01-01T00:00:00Z", strategy: .iso8601)
        let order = try #require(schedule.collections[Schedule.defaultCollection]?.first?.order)
        let days = schedule.recent(at: epoch, zone: utc)
        #expect(days.count == 30)
        #expect(Set(days.map { $0.lesson.character }).count == 30)
        #expect(days.first?.lesson.character == order.first)
        #expect(days[1].lesson.character == order.last)
        #expect(days.last?.date == epoch.addingTimeInterval(-29 * 86400))
        let cycles = schedule.days(from: epoch, offsets: Array(0 ..< 2 * order.count), zone: utc).map(\.lesson.character)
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

    @Test func updateStartsOnItsDateAndKeepsEarlierDates() throws {
        let now = try Date("2026-03-02T12:00:00Z", strategy: .iso8601)
        let days = fixture.recent(at: now, zone: utc)
        #expect(days.count == 30)
        #expect(days.prefix(4).map(\.lesson.character) == ["火", "木", "水", "山"])
        let original = Schedule(lessons: fixture.lessons, collections: ["everyday": [first]])
        let cutover = try Date("2026-03-01T00:00:00Z", strategy: .iso8601)
        for day in days where day.date < cutover {
            #expect(day.lesson == original.days(from: day.date, offsets: [0], zone: utc).first?.lesson)
        }
    }

    @Test(arguments: [("2026-02-28T15:59:59Z", "水"), ("2026-02-28T16:00:00Z", "木")])
    func updateStartsAtLocalMidnight(instant: String, expected: String) throws {
        let shanghai = try #require(TimeZone(identifier: "Asia/Shanghai"))
        let now = try Date(instant, strategy: .iso8601)
        #expect(fixture.recent(at: now, zone: shanghai).first?.lesson.character == expected)
    }

    @Test func datesBeforeTheFirstVersionUseIt() throws {
        let june = try Date("2026-06-01T12:00:00Z", strategy: .iso8601)
        let hsk = fixture.recent(at: june, collection: "hsk1", zone: utc)
        #expect(hsk.count == 30)
        #expect(hsk.prefix(3).map(\.lesson.character) == ["土", "木", "土"])
        let early = try Date("2025-12-30T12:00:00Z", strategy: .iso8601)
        #expect(fixture.recent(at: early, zone: utc).first?.lesson.character == "水")
    }

    @Test(arguments: [
        ("America/Santiago", "2026-09-06", "2026-09-09T15:00:00Z"),
        ("America/Havana", "2026-03-08", "2026-03-11T16:00:00Z"),
    ])
    func versionStartingOnSkippedMidnightCountsWholeDays(zone: String, start: String, instant: String) throws {
        let local = try #require(TimeZone(identifier: zone))
        let schedule = Schedule(lessons: fixture.lessons, collections: ["everyday": [Schedule.Version(start: start, order: ["山", "水", "火", "木", "土"])]])
        let days = try schedule.recent(at: Date(instant, strategy: .iso8601), zone: local)
        #expect(days.prefix(4).map(\.lesson.character) == ["木", "火", "水", "山"])
    }

    @Test(arguments: [
        ([first, Schedule.Version(start: "2026-02-30", order: ["木"])], stub("山")),
        ([first, Schedule.Version(start: "2026-03-01", order: [])], stub("山")),
        ([Schedule.Version(start: "2026-01-01", order: ["龘"])], Lesson.sample),
    ])
    func unusableEntriesFallBack(versions: [Schedule.Version], expected: Lesson) throws {
        let schedule = Schedule(lessons: fixture.lessons, collections: ["everyday": versions])
        let now = try Date("2026-03-02T12:00:00Z", strategy: .iso8601)
        #expect(schedule.recent(at: now, zone: utc).first?.lesson == expected)
    }

    @Test func switchingCollectionsRecalculatesAndRestores() throws {
        let june = try Date("2026-06-01T12:00:00Z", strategy: .iso8601)
        let everyday = fixture.recent(at: june, zone: utc)
        let hsk = fixture.recent(at: june, collection: "hsk1", zone: utc)
        #expect(hsk.map(\.date) == everyday.map(\.date))
        #expect(everyday.first?.lesson.character == "木")
        #expect(hsk.first?.lesson.character == "土")
        #expect(fixture.recent(at: june, collection: "everyday", zone: utc).map(\.lesson) == everyday.map(\.lesson))
        #expect(fixture.recent(at: june, collection: "hsk7", zone: utc).map(\.lesson) == everyday.map(\.lesson))
    }

    @Test(arguments: [
        (String?.none, "everyday"),
        ("hsk1", "hsk1"),
        ("hsk7", "everyday"),
        ("", "everyday"),
    ])
    func savedCollectionFallsBackToTheDefault(saved: String?, expected: String) {
        #expect(fixture.collection(saved: saved) == expected)
    }

    @Test func collectionChoicesListEveryBundledCollectionInOrder() {
        #expect(Schedule.collectionNames.map(\.id) == ["everyday", "hsk1", "hsk2", "hsk3", "hsk4", "hsk5", "hsk6", "hsk7-9"])
        #expect(Schedule.collectionNames.map(\.name) == [
            "Everyday Chinese", "HSK 3.0 Level 1", "HSK 3.0 Level 2", "HSK 3.0 Level 3",
            "HSK 3.0 Level 4", "HSK 3.0 Level 5", "HSK 3.0 Level 6", "HSK 3.0 Levels 7–9",
        ])
        #expect(Set(Schedule.collectionNames.map(\.id)) == Set(schedule.collections.keys))
    }

    @Test(arguments: ["2026-03-08T06:59:59Z", "2026-11-01T05:59:59Z"])
    func widgetMatchesHomeAcrossDST(instant: String) throws {
        let plugIns = try #require(Bundle.main.builtInPlugInsURL)
        let widgetBundle = try #require(Bundle(url: plugIns.appending(path: "DailyWidget.appex")))
        let widgetSchedule = Schedule(bundle: widgetBundle)
        try #require(
            widgetSchedule.lessons == schedule.lessons && widgetSchedule.collections == schedule.collections,
            "Widget must load the same catalog and schedules as the app"
        )

        let time = try Date(instant, strategy: .iso8601)
        let zone = try #require(TimeZone(identifier: "America/New_York"))
        let timeline = widgetSchedule.upcoming(at: time, zone: zone)
        #expect(timeline.count == 8)
        #expect(timeline[1].date.timeIntervalSince(timeline[0].date) != 86400)
        for day in timeline {
            #expect(schedule.recent(at: day.date, zone: zone).first?.lesson == day.lesson)
            let before = schedule.recent(at: day.date.addingTimeInterval(-1), zone: zone)
            #expect(before.first?.lesson != day.lesson)
        }
    }

    @Test func sameLocalDate() throws {
        let instant = try Date("2026-01-01T04:30:00Z", strategy: .iso8601)
        let west = try #require(TimeZone(identifier: "America/New_York"))
        let east = try #require(TimeZone(identifier: "Asia/Shanghai"))
        #expect(schedule.recent(at: instant, zone: west).first?.lesson.character == schedule.collections[Schedule.defaultCollection]?.first?.order.last)
        #expect(schedule.recent(at: instant, zone: east).first?.lesson.character == schedule.collections[Schedule.defaultCollection]?.first?.order.first)
    }

    @Test func missingCatalogUsesFallback() throws {
        let bundle = Bundle(for: TestBundleMarker.self)
        try #require(bundle.url(forResource: "lessons", withExtension: "json") == nil)
        let fallback = Schedule(bundle: bundle)
        #expect(fallback.lessons == [.sample])
        let days = fallback.recent(at: .now)
        #expect(days.count == 30)
        #expect(days.allSatisfy { $0.lesson == .sample })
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
