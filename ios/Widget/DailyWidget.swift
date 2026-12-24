// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import WidgetKit

extension DailyLesson: TimelineEntry {}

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

private struct LockScreenView: View {
    let entry: DailyLesson

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(entry.spelling).font(.system(size: 23, weight: .bold))
            Text(entry.pinyin).font(.system(size: 14))
            Text(entry.gloss).font(.system(size: 13)).foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .frame(maxWidth: .infinity, alignment: .leading)
        .containerBackground(.clear, for: .widget)
        .widgetURL(DailyLesson.homeURL)
        .accessibilityElement(children: .combine)
    }
}

private struct DailyWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DailyLesson

    var body: some View {
        if family == .systemSmall {
            PaperView(entry: entry)
        } else {
            LockScreenView(entry: entry)
        }
    }
}

@main
struct DailyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DailyHanzi", provider: Provider()) { entry in
            DailyWidgetView(entry: entry)
        }
        .configurationDisplayName("Hanzi of the day")
        .description("A Chinese character or word, its pinyin and meaning.")
        .supportedFamilies([.accessoryRectangular, .systemSmall])
    }
}

#Preview(as: .systemSmall) {
    DailyWidget()
} timeline: {
    DailyLesson(date: .now, content: .hanzi(.sample))
}
