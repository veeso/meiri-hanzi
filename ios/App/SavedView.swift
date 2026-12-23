import SwiftUI

/// The saved characters, newest first. Opens each lesson without a date or collection.
struct SavedView: View {
    let schedule: Schedule
    @AppStorage(SavedCharacters.key) private var saved = ""
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .subheadline) private var glossSize = 14.0

    var body: some View {
        let lessons = SavedCharacters.selection(saved: saved, schedule: schedule).compactMap { schedule.lesson(for: $0) }
        Group {
            if lessons.isEmpty {
                // Center the message, and scroll it once large text no longer fits.
                ViewThatFits(in: .vertical) {
                    emptyMessage
                    ScrollView { emptyMessage }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                list(lessons)
            }
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle("Saved")
        .navigationDestination(for: String.self) { character in
            if let lesson = schedule.lesson(for: character) {
                LessonView(lesson: lesson)
                    .navigationTitle("Saved")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) { BookmarkButton(character: character) }
                    }
            }
        }
    }

    private var emptyMessage: some View {
        VStack(spacing: 4) {
            Image(systemName: "bookmark")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
                .padding(.bottom, 8)
                .accessibilityHidden(true)
            Text("No saved characters").font(.headline)
            Text("Tap the bookmark in a lesson to keep it here.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .padding()
    }

    private func list(_ lessons: [Lesson]) -> some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(lessons, id: \.character) { lesson in
                    NavigationLink(value: lesson.character) { row(lesson) }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(lesson.character), \(lesson.pinyin), \(lesson.gloss)")
                        .accessibilityIdentifier("savedLesson")
                    if lesson.character != lessons.last?.character {
                        Divider()
                    }
                }
            }
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }

    private func row(_ lesson: Lesson) -> some View {
        // Large text needs the whole width, so the reading moves under the character.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 3))
            : AnyLayout(HStackLayout(spacing: 12))
        return HStack(spacing: 12) {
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
