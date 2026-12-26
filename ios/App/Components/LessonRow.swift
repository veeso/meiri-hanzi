// SPDX-License-Identifier: MPL-2.0

import MeiriHanziCore
import SwiftUI

/// One character or word in a list with its readings and meanings. Wrap it in a link.
struct LessonRow: View {
    let character: String
    let readings: [Lesson.Reading]
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .subheadline) private var glossSize = 14.0

    init(character: String, readings: [Lesson.Reading]) {
        self.character = character
        self.readings = readings
    }

    /// The row for a lesson, with its primary reading only.
    init(lesson: Lesson) {
        self.init(character: lesson.character, readings: Array(lesson.readings.prefix(1)))
    }

    var body: some View {
        // Large text needs the whole width, so the reading moves under the character.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 3))
            : AnyLayout(HStackLayout(spacing: 12))
        HStack(spacing: 12) {
            layout {
                // A word of four characters keeps one line.
                Text(character)
                    .font(.largeTitle)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(minWidth: 36)
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(readings.indices, id: \.self) { index in
                        Text(readings[index].pinyin).font(.system(.title3, design: .serif))
                        Text(readings[index].meanings.joined(separator: "; "))
                            .font(.system(size: glossSize))
                            .foregroundStyle(.secondary)
                    }
                }
                .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .frame(minHeight: 64)
        .contentShape(Rectangle())
    }
}
