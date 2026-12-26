// SPDX-License-Identifier: MPL-2.0

import Foundation
import MeiriHanziCore

/// The catalog this target bundles and the choices the app and the widget share.
extension Schedule {
    static let shared = Schedule(bundle: .main)
    /// The App Group that the app and the widget share.
    static let appGroup = "group.dev.veeso.meirihanzi"
    static let collectionKey = "collection"
    static let includeWordsInDailyLessonsKey = "includeWordsInDailyLessons"
    /// Saved collection store, shared with the widget; standard defaults when the group is unavailable.
    static let preferences = UserDefaults(suiteName: appGroup) ?? .standard

    var savedSelection: [String] {
        selection(saved: Schedule.preferences.string(forKey: Schedule.collectionKey))
    }

    /// Only a saved Boolean `false` leaves words out; a missing or invalid value includes them.
    static func includeWords(saved: Any?) -> Bool {
        // A number or a string can also read as false, so check the stored type.
        guard let number = saved as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() else { return true }
        return number.boolValue
    }

    static var savedIncludeWords: Bool {
        includeWords(saved: preferences.object(forKey: includeWordsInDailyLessonsKey))
    }
}
