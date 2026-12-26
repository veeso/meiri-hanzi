// SPDX-License-Identifier: MPL-2.0

import MeiriHanziCore
import SwiftUI

extension EnvironmentValues {
    /// The catalog that lesson screens resolve saved characters and words against.
    @Entry var lessonSchedule = Schedule.shared
}

/// Saves or removes one character or word. Lesson screens put it in their navigation bar.
struct BookmarkButton: View {
    let spelling: String
    @AppStorage(SavedCharacters.key) private var saved = ""
    @Environment(\.lessonSchedule) private var schedule
    /// Counts taps, so only a tap gives feedback and not a swipe or a launch.
    @State private var taps = 0

    var body: some View {
        let isSaved = SavedCharacters.selection(saved: saved, schedule: schedule).contains(spelling)
        let save = spelling.count > 1 ? "Save word" : "Save character"
        Button(isSaved ? "Remove from Saved" : save, systemImage: isSaved ? "bookmark.fill" : "bookmark") {
            var ids = SavedCharacters.selection(saved: saved, schedule: schedule)
            SavedCharacters.toggle(spelling, in: &ids)
            saved = ids.joined(separator: ",")
            taps += 1
        }
        // A bar can ask for filled symbols, which would make both states look saved.
        .environment(\.symbolVariants, .none)
        .tint(.vermilion)
        .sensoryFeedback(.impact(weight: .light), trigger: taps)
        .accessibilityIdentifier("lessonBookmark")
    }
}
