// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The saved characters, newest first. Opens each lesson without a date or collection.
struct SavedView: View {
    let schedule: Schedule
    @AppStorage(SavedCharacters.key) private var saved = ""

    var body: some View {
        let lessons = SavedCharacters.selection(saved: saved, schedule: schedule).compactMap { schedule.lesson(for: $0) }
        Group {
            if lessons.isEmpty {
                CenteredMessage(systemImage: "bookmark", title: "No saved characters",
                                detail: "Tap the bookmark in a lesson to keep it here.")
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

    private func list(_ lessons: [Lesson]) -> some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(lessons, id: \.character) { lesson in
                    NavigationLink(value: lesson.character) { LessonRow(lesson: lesson) }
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
}

/// A symbol, headline and explanation in the middle of the space, scrolling once large text no longer fits.
struct CenteredMessage: View {
    let systemImage: String
    let title: LocalizedStringKey
    let detail: LocalizedStringKey

    var body: some View {
        ViewThatFits(in: .vertical) {
            message
            ScrollView { message }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var message: some View {
        VStack(spacing: 4) {
            Image(systemName: systemImage)
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
                .padding(.bottom, 8)
                .accessibilityHidden(true)
            Text(title).font(.headline)
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .padding()
    }
}
