// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import MeiriHanziCore
import Testing

private func spoken(_ character: String, _ pinyin: String) -> Lesson {
    Lesson(character: character, readings: [Lesson.Reading(pinyin: pinyin, meanings: ["a"])], words: [], sentence: nil)
}

private func stub(_ character: String) -> Lesson {
    spoken(character, "a")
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
    let utc = TimeZone.gmt

    @Test func updateStartsOnItsDateAndKeepsEarlierDates() throws {
        let now = try Date("2026-03-02T12:00:00Z", strategy: .iso8601)
        let days = fixture.recent(at: now, includeWords: false, zone: utc)
        #expect(days.count == 30)
        #expect(days.prefix(4).map(\.spelling) == ["火", "木", "水", "山"])
        let original = Schedule(lessons: fixture.catalog.lessons, collections: ["everyday": [first]])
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
        let schedule = Schedule(lessons: fixture.catalog.lessons, collections: ["everyday": [Schedule.Version(start: start, order: ["山", "水", "火", "木", "土"])]])
        let days = try schedule.recent(at: Date(instant, strategy: .iso8601), includeWords: false, zone: local)
        #expect(days.prefix(4).map(\.spelling) == ["木", "火", "水", "山"])
    }

    @Test(arguments: [
        ([first, Schedule.Version(start: "2026-02-30", order: ["木"])], stub("山")),
        ([first, Schedule.Version(start: "2026-03-01", order: [])], stub("山")),
        ([Schedule.Version(start: "2026-01-01", order: ["龘"])], Lesson.sample),
    ])
    func unusableEntriesFallBack(versions: [Schedule.Version], expected: Lesson) throws {
        let schedule = Schedule(lessons: fixture.catalog.lessons, collections: ["everyday": versions])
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
}
