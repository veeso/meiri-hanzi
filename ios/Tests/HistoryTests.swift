// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Meiri_Hanzi
@testable import MeiriHanziCore
import Testing

struct HistoryTests {
    @Test func groupsTheWindowByLocalMonthNewestFirst() throws {
        let shanghai = try #require(TimeZone(identifier: "Asia/Shanghai"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = shanghai
        let now = try #require(calendar.date(from: DateComponents(year: 2027, month: 3, day: 14, hour: 12)))
        let days = Schedule.shared.recent(at: now, includeWords: false, zone: shanghai)
        let months = History.months(days, calendar: calendar)
        #expect(months.map(\.days.count) == [14, 16])
        let march = try #require(calendar.date(from: DateComponents(year: 2027, month: 3, day: 1)))
        let february = try #require(calendar.date(from: DateComponents(year: 2027, month: 2, day: 1)))
        #expect(months.map(\.start) == [march, february])
        #expect(months.flatMap(\.days).map(\.date) == days.map(\.date))
    }

    @Test func adjacentStopsAtBothEnds() throws {
        let utc = try #require(TimeZone(identifier: "UTC"))
        let now = try Date("2027-03-14T12:00:00Z", strategy: .iso8601)
        let days = Schedule.shared.recent(at: now, includeWords: false, zone: utc)
        let date = days.map(\.date)
        #expect(History.adjacent(to: date[1], newer: true, in: days) == date[0])
        #expect(History.adjacent(to: date[1], newer: false, in: days) == date[2])
        #expect(History.adjacent(to: date[0], newer: true, in: days) == nil)
        #expect(History.adjacent(to: date[29], newer: false, in: days) == nil)
        #expect(History.adjacent(to: date[29], newer: true, in: days) == date[28])
        #expect(History.adjacent(to: date[29].addingTimeInterval(-86400), newer: true, in: days) == nil)
    }
}
