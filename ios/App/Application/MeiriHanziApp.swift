// SPDX-License-Identifier: MPL-2.0

import MeiriHanziCore
import SwiftUI

@main
struct MeiriHanziApp: App {
    @UIApplicationDelegateAdaptor(ReminderDelegate.self) private var delegate

    #if DEBUG
        init() {
            // Set up the app's persistent domain in a separate launch from playback.
            let defaults = UserDefaults.standard
            switch ProcessInfo.processInfo.environment["UITEST_STROKE_PREFERENCES"] {
            case "seed":
                defaults.set(StrokeSpeed.slow.rawValue, forKey: StrokePlayback.speedKey)
                defaults.set(true, forKey: StrokePlayback.autoPlayKey)
            case "clear":
                defaults.removeObject(forKey: StrokePlayback.speedKey)
                defaults.removeObject(forKey: StrokePlayback.autoPlayKey)
            default:
                break
            }
            if ProcessInfo.processInfo.environment["UITEST_SETTINGS"] == "clear" {
                Schedule.preferences.removeObject(forKey: Schedule.collectionKey)
                Schedule.preferences.removeObject(forKey: Schedule.includeWordsInDailyLessonsKey)
                let keys = [Appearance.key, StrokePlayback.speedKey, StrokePlayback.autoPlayKey, Reminders.key, SavedCharacters.key]
                for key in keys {
                    defaults.removeObject(forKey: key)
                }
            }
        }
    #endif

    var body: some Scene {
        WindowGroup {
            HomeView()
                .tint(.vermilion)
        }
    }
}
