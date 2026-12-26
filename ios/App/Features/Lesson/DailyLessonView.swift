// SPDX-License-Identifier: MPL-2.0

import MeiriHanziCore
import SwiftUI

/// The lesson a date of the schedule shows.
struct DailyLessonView: View {
    let day: DailyLesson

    var body: some View {
        switch day.content {
        case let .hanzi(lesson): LessonView(lesson: lesson, day: day)
        case let .word(word): WordLessonView(word: word, day: day)
        }
    }
}
