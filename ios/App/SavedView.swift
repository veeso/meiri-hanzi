// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The saved characters and words, newest first. Opens each lesson without a date or collection.
struct SavedView: View {
    let schedule: Schedule
    @AppStorage(SavedCharacters.key) private var saved = ""

    var body: some View {
        let spellings = SavedCharacters.selection(saved: saved, schedule: schedule)
        Group {
            if spellings.isEmpty {
                CenteredMessage(systemImage: "bookmark", title: "Nothing saved yet",
                                detail: "Tap the bookmark in a lesson to keep it here.")
            } else {
                list(spellings)
            }
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle("Saved")
        .navigationDestination(for: String.self) { spelling in
            destination(spelling)
                .navigationTitle("Saved")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) { BookmarkButton(spelling: spelling) }
                }
        }
    }

    @ViewBuilder private func destination(_ spelling: String) -> some View {
        if let lesson = schedule.lesson(for: spelling) {
            LessonView(lesson: lesson)
        } else if let word = schedule.word(for: spelling) {
            WordLessonView(word: word)
        }
    }

    private func list(_ spellings: [String]) -> some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(spellings, id: \.self) { spelling in
                    let row = row(spelling)
                    NavigationLink(value: spelling) { row }
                        .buttonStyle(.plain)
                        .accessibilityLabel(([spelling] + row.readings.flatMap { [$0.pinyin, $0.meanings.joined(separator: "; ")] })
                            .joined(separator: ", "))
                        .accessibilityIdentifier("savedLesson")
                    if spelling != spellings.last {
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

    /// A character shows its primary reading, a word its only one.
    private func row(_ spelling: String) -> LessonRow {
        if let word = schedule.word(for: spelling) {
            LessonRow(character: spelling, readings: [Lesson.Reading(pinyin: word.pinyin, meanings: [word.english])])
        } else {
            LessonRow(character: spelling, readings: Array((schedule.lesson(for: spelling)?.readings ?? []).prefix(1)))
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
