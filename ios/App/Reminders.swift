// SPDX-License-Identifier: MPL-2.0

import UIKit
import UserNotifications

/// The optional daily reminder: one local notification per day for the next 30 days, each carrying that day's character or word.
/// Replacing the pending set on every activation cancels today's reminder, so the pending reminder is the "not opened yet" flag.
enum Reminders {
    static let key = "dailyReminder"
    static let hour = 18
    /// Tomorrow through this many days ahead.
    static let dayCount = 30

    struct Request: Equatable {
        /// `reminder-YYYY-MM-DD`, so adding a second request for a day replaces the first.
        let id: String
        /// Gregorian year, month, day and hour with no time zone, so it follows the device.
        let date: DateComponents
        let title: String
        let body: String
    }

    static func requests(at now: Date, collections: [String], includeWords: Bool,
                         schedule: Schedule = .shared, zone: TimeZone = .current) -> [Request]
    {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return schedule.days(from: now, offsets: Array(1 ... dayCount), collections: collections, includeWords: includeWords, zone: zone).map { day in
            let parts = calendar.dateComponents([.year, .month, .day], from: day.date)
            let date = DateComponents(calendar: Calendar(identifier: .gregorian), year: parts.year, month: parts.month, day: parts.day, hour: hour)
            let title: String
            let body: String
            switch day.content {
            case let .hanzi(lesson):
                title = "\(lesson.character) is today’s Hanzi"
                body = if let word = lesson.words.first {
                    "\(lesson.pinyin), “\(lesson.gloss)”. You’ll see it in \(word.chinese), \(word.english)."
                } else {
                    "It’s read \(lesson.pinyin) and means “\(lesson.gloss)”."
                }
            case let .word(word):
                title = "\(word.chinese) is today’s word"
                body = "\(word.pinyin), “\(word.english)”."
            }
            return Request(
                id: String(format: "reminder-%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0),
                date: date,
                title: title,
                body: body
            )
        }
    }
}

extension Reminders {
    /// Posted on the main thread when the learner taps a reminder.
    static let tapped = Notification.Name("ReminderTapped")

    /// The latest replacement of the pending reminders.
    @MainActor private static var replacement: Task<Void, Never>?

    /// Removes every pending reminder, then adds `requests(...)` when the preference is on
    /// and notifications are authorized or provisional. Calls run in order, so the latest choices finish last.
    @MainActor
    static func reschedule(at now: Date, collections: [String], includeWords: Bool, schedule: Schedule) async {
        let previous = replacement
        let task = Task {
            await previous?.value
            await replace(at: now, collections: collections, includeWords: includeWords, schedule: schedule)
        }
        replacement = task
        await task.value
    }

    private static func replace(at now: Date, collections: [String], includeWords: Bool, schedule: Schedule) async {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        let status = await center.notificationSettings().authorizationStatus
        guard UserDefaults.standard.bool(forKey: key), status == .authorized || status == .provisional else { return }
        for request in requests(at: now, collections: collections, includeWords: includeWords, schedule: schedule) {
            let content = UNMutableNotificationContent()
            content.title = request.title
            content.body = request.body
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: request.date, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: request.id, content: content, trigger: trigger))
        }
    }

    /// The first launch shows the iOS notification prompt, and allowing it turns the reminder on.
    /// iOS records the answer, so nothing else is stored and the prompt never repeats.
    static func askOnFirstLaunch() async {
        guard await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .notDetermined else { return }
        if await requestAuthorization() { UserDefaults.standard.set(true, forKey: key) }
    }

    /// Asks iOS for `.alert` and `.sound`; returns whether reminders may be sent.
    static func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }
}

/// Installs itself as the notification delegate at launch, so a tap that cold launches the app is delivered.
/// It has no `willPresent`: with the app open, today's reminder no longer exists.
final class ReminderDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_: UIApplication, didFinishLaunchingWithOptions _: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func userNotificationCenter(_: UNUserNotificationCenter, didReceive _: UNNotificationResponse) async {
        await MainActor.run { NotificationCenter.default.post(name: Reminders.tapped, object: nil) }
    }
}
