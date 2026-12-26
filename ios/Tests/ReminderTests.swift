// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Meiri_Hanzi
@testable import MeiriHanziCore
import Testing

struct ReminderTests {
    private func civil(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int, in zone: TimeZone) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    @Test func requestsStartTomorrowAndUseLocalCivilDays() throws {
        let la = try #require(TimeZone(identifier: "America/Los_Angeles"))
        // 23:30 on March 14 in Los Angeles is already March 15 in UTC.
        let requests = Reminders.requests(at: civil(2027, 3, 14, 23, 30, in: la), collections: ["everyday"], includeWords: false, zone: la)
        #expect(requests.count == 30)
        let first = try #require(requests.first)
        #expect([first.date.year, first.date.month, first.date.day, first.date.hour] == [2027, 3, 15, 18])
        #expect(first.date.minute == nil || first.date.minute == 0)
        #expect(first.date.calendar?.identifier == .gregorian)
        #expect(first.date.timeZone == nil, "Reminders follow the device to a new time zone")
        #expect(first.id == "reminder-2027-03-15")
        let last = try #require(requests.last)
        #expect([last.date.year, last.date.month, last.date.day] == [2027, 4, 13])
        #expect(Set(requests.map(\.id)).count == 30)
    }

    @Test func requestsKeepSixPMAcrossDaylightSaving() throws {
        let rome = try #require(TimeZone(identifier: "Europe/Rome"))
        // Clocks go forward on March 28, 2027 in Rome.
        let requests = Reminders.requests(at: civil(2027, 3, 27, 9, 0, in: rome), collections: ["everyday"], includeWords: false, zone: rome)
        #expect(requests.prefix(2).map { [$0.date.day, $0.date.hour] } == [[28, 18], [29, 18]])
    }

    @Test func wordReminderUsesStandaloneMeaning() throws {
        let now = civil(2026, 1, 28, 12, 0, in: .gmt)
        let requests = Reminders.requests(at: now, collections: ["hsk1"],
                                          includeWords: true, zone: .gmt)
        let first = try #require(requests.first)
        #expect(first.title == "学生 is today’s word")
        #expect(first.body == "xuéshēng, “student”.")
    }

    @Test(arguments: [(["everyday"], "行"), (["hsk1", "hsk2"], "走")])
    func remindersMatchTodayForTheSelection(collections: [String], character: String) throws {
        // The Settings UI tests pin March 14, 2027 to 行 and 走 for these selections.
        let utc = TimeZone.gmt
        let requests = Reminders.requests(at: civil(2027, 3, 13, 12, 0, in: utc), collections: collections, includeWords: false, zone: utc)
        #expect(try #require(requests.first).title.hasPrefix(character))
        for (offset, request) in requests.enumerated() {
            let today = try #require(Schedule.shared.recent(at: civil(2027, 3, 14 + offset, 12, 0, in: utc), collections: collections, includeWords: false, zone: utc).first)
            #expect(request.title.hasPrefix(today.spelling))
        }
    }

    @Test(arguments: [
        ([Lesson.Example(chinese: "想法", pinyin: "xiǎngfa", english: "idea"), Lesson.Example(chinese: "想要", pinyin: "xiǎngyào", english: "to want")],
         "xiǎng, “think; want to”. You’ll see it in 想法, idea."),
        ([], "It’s read xiǎng and means “think; want to”."),
    ])
    func copyLeadsWithTheCharacter(words: [Lesson.Example], body: String) throws {
        let lesson = Lesson(character: "想", readings: [.init(pinyin: "xiǎng", meanings: ["think", "want to"])], words: words, sentence: nil)
        let schedule = Schedule(lessons: [lesson], collections: ["everyday": [Schedule.Version(start: "2026-01-01", order: ["想"])]])
        let request = try #require(Reminders.requests(at: civil(2027, 1, 1, 8, 0, in: .gmt), collections: ["everyday"], includeWords: false, schedule: schedule, zone: .gmt).first)
        #expect(request.title == "想 is today’s Hanzi")
        #expect(request.body == body, "The first common word is used; without words the body falls back to the meaning")
    }
}
