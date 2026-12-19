import Foundation
@testable import Meiri_Hanzi
import Testing

private final class TestBundleMarker: NSObject {}

struct ScheduleTests {
    let schedule = Schedule.shared
    let utc = TimeZone.gmt

    @Test func completeDeck() throws {
        let catalog = try #require(Bundle.main.url(forResource: "lessons", withExtension: "json"))
        let lessons = try LessonCheck.decodeCatalog(Data(contentsOf: catalog))
        #expect(lessons.count == 120)
        #expect(schedule.lessons == lessons)
        let book = try #require(StrokeBook.shared)
        #expect(Set(book.strokes.keys) == Set(lessons.map(\.character)))
        #expect(Set(book.medians.keys) == Set(lessons.map(\.character)))
        #expect(LessonCheck.problems(in: lessons, strokes: book) == [])
        #expect(book.strokes(for: "想").count == 13)
        #expect(Bundle.main.url(forResource: "ARPHICPL", withExtension: "TXT") != nil)
    }

    @Test func starterOrderIsPreserved() {
        #expect(schedule.lessons.map(\.character).joined() == "想山写月走茶明心雨看家水吃天书爱早风笑人学花口火听年高梦木问白友上星坐鱼大路读夜金开南字小飞云好气说门红春手买安生光回新日进马晚海找忙长文下声东饭来冷力草知点黄出牛正北带秋才狗立真衣空给快车见名雪西做黑村足美到外热地动低鸟行城男道女远本玩冬")
    }

    @Test func archiveAndRollover() throws {
        let epoch = try Date("2026-01-01T00:00:00Z", strategy: .iso8601)
        let days = schedule.recent(at: epoch, zone: utc)
        #expect(days.count == 30)
        #expect(Set(days.map { $0.lesson.character }).count == 30)
        #expect(days.first?.lesson.character == "想")
        #expect(days[1].lesson == schedule.lessons.last)
        #expect(days.last?.date == epoch.addingTimeInterval(-29 * 86400))
        let cycle = schedule.days(from: epoch, offsets: [120], zone: utc)
        #expect(cycle.first?.lesson == days.first?.lesson)
    }

    @Test(arguments: ["2026-03-08T06:59:59Z", "2026-11-01T05:59:59Z"])
    func widgetMatchesHomeAcrossDST(instant: String) throws {
        let plugIns = try #require(Bundle.main.builtInPlugInsURL)
        let widgetBundle = try #require(Bundle(url: plugIns.appending(path: "DailyWidget.appex")))
        let widgetSchedule = Schedule(bundle: widgetBundle)
        try #require(widgetSchedule.lessons == schedule.lessons, "Widget must load the same catalog as the app")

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
        #expect(schedule.recent(at: instant, zone: west).first?.lesson == schedule.lessons.last)
        #expect(schedule.recent(at: instant, zone: east).first?.lesson.character == "想")
    }

    @Test func missingCatalogUsesFallback() throws {
        let bundle = Bundle(for: TestBundleMarker.self)
        try #require(bundle.url(forResource: "lessons", withExtension: "json") == nil)
        let fallback = Schedule(bundle: bundle)
        #expect(fallback.lessons == [.sample])
    }
}
