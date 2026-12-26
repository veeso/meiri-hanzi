// SPDX-License-Identifier: MPL-2.0

import MeiriHanziCore
import SwiftUI
import WidgetKit

extension DailyLesson: @retroactive TimelineEntry {}

struct Provider: TimelineProvider {
    func placeholder(in _: Context) -> DailyLesson {
        DailyLesson(date: .now, content: .hanzi(.sample))
    }

    func getSnapshot(in context: Context, completion: @escaping (DailyLesson) -> Void) {
        completion(entries().first ?? placeholder(in: context))
    }

    func getTimeline(in _: Context, completion: @escaping (Timeline<DailyLesson>) -> Void) {
        completion(Timeline(entries: entries(), policy: .atEnd))
    }

    /// Today and the next seven midnights, as the app's saved choices show them.
    private func entries() -> [DailyLesson] {
        Schedule.shared.upcoming(at: .now, collections: Schedule.shared.savedSelection, includeWords: Schedule.savedIncludeWords)
    }
}
