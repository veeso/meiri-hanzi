// SPDX-License-Identifier: MPL-2.0

import UIKit
import UserNotifications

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
