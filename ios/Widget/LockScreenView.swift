// SPDX-License-Identifier: MPL-2.0

import MeiriHanziCore
import SwiftUI
import WidgetKit

struct LockScreenView: View {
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
