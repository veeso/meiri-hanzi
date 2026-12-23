import SwiftUI

/// One lesson in a list: the character, its primary reading and meanings. Wrap it in a link.
struct LessonRow: View {
    let lesson: Lesson
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .subheadline) private var glossSize = 14.0

    var body: some View {
        // Large text needs the whole width, so the reading moves under the character.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 3))
            : AnyLayout(HStackLayout(spacing: 12))
        HStack(spacing: 12) {
            layout {
                Text(lesson.character)
                    .font(.largeTitle)
                    .frame(minWidth: 36)
                VStack(alignment: .leading, spacing: 3) {
                    Text(lesson.pinyin).font(.system(.title3, design: .serif))
                    Text(lesson.gloss)
                        .font(.system(size: glossSize))
                        .foregroundStyle(.secondary)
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
