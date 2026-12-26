// SPDX-License-Identifier: MPL-2.0

import MeiriHanziCore
import SwiftUI
import WidgetKit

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
