// SPDX-License-Identifier: MPL-2.0

import MeiriHanziCore
import SwiftUI

/// A whole word with its characters side by side. The word stays on screen while its characters change.
struct WordLessonView: View {
    let word: WordLesson
    /// The date of a word opened from the daily schedule.
    var day: DailyLesson?
    /// The position of the character on the card. A word can repeat a character.
    @State private var selected: Int? = 0
    @State private var split = false
    @State private var speech = ReadingSpeech()
    @State private var noVoice = false
    @Environment(\.lessonSchedule) private var schedule
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var spellingSize = 56.0
    @ScaledMetric(relativeTo: .largeTitle) private var characterSize = 72.0

    var body: some View {
        let lessons = word.characters.compactMap { schedule.catalog.lesson(for: $0) }
        ZStack {
            if split {
                HStack(spacing: 0) {
                    ScrollView {
                        study(lessons).padding()
                    }
                    .frame(maxWidth: .infinity)
                    ScrollView {
                        details(alignment: .leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
                    }
                    .frame(maxWidth: .infinity)
                }
            } else {
                ScrollView {
                    VStack(spacing: 24) {
                        study(lessons)
                        details(alignment: .center)
                    }
                    .frame(maxWidth: 600)
                    .frame(maxWidth: .infinity)
                    .padding()
                }
            }
        }
        .onGeometryChange(for: Bool.self) { LessonView.isSplit($0.size) } action: { split = $0 }
        .background(Color(uiColor: .systemGroupedBackground))
        .onDisappear { speech.stop() }
        .mandarinVoiceAlert(isPresented: $noVoice)
    }

    private func study(_ lessons: [Lesson]) -> some View {
        VStack(spacing: 16) {
            if let day {
                Text(day.date, format: .dateTime.weekday(.wide).month(.wide).day())
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Text(word.chinese)
                .font(.system(size: spellingSize))
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("wordSpelling")
            selector(lessons)
            cards(lessons)
        }
        .frame(maxWidth: .infinity)
    }

    private func selector(_ lessons: [Lesson]) -> some View {
        HStack(spacing: 8) {
            ForEach(lessons.indices, id: \.self) { index in
                let isSelected = index == selected
                Button {
                    withAnimation(reduceMotion ? nil : .default) { selected = index }
                } label: {
                    Text(lessons[index].character)
                        .font(.title2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .frame(minWidth: 52, minHeight: 44)
                        .background(isSelected ? Color.vermilion : Color(uiColor: .secondarySystemGroupedBackground),
                                    in: RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityHint("Character \(index + 1) of \(lessons.count)")
            }
        }
    }

    /// One page per character. Its own horizontal scroll view keeps a swipe on the card from turning a History page.
    private func cards(_ lessons: [Lesson]) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    ForEach(lessons.indices, id: \.self) { index in
                        card(lessons[index])
                            .accessibilityHidden(index != selected)
                            .containerRelativeFrame(.horizontal)
                            .id(index)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $selected)
            .scrollIndicators(.hidden)
            // Rotating rebuilds the scroll view, which would otherwise show the first character.
            .onAppear { proxy.scrollTo(selected) }
        }
    }

    private func card(_ lesson: Lesson) -> some View {
        NavigationLink {
            CharacterLessonView(lesson: lesson)
        } label: {
            VStack(spacing: 4) {
                Text(lesson.character).font(.system(size: characterSize))
                Text(lesson.pinyin).font(.system(.title2, design: .serif))
                Text(lesson.gloss)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                HStack(spacing: 4) {
                    Text("Open lesson")
                    Image(systemName: "chevron.right")
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.vermilion)
                .padding(.top, 8)
            }
            .padding()
            .frame(maxWidth: .infinity)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Open \(lesson.character)")
        .accessibilityValue("\(lesson.pinyin), \(lesson.gloss)")
        .accessibilityIdentifier("openWordCharacter")
    }

    private func details(alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 24) {
            Text(Schedule.collectionName(word.collection))
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: Capsule())
                .accessibilityIdentifier("lessonCollection")
            ReadingRow(alignment: alignment) {
                Text(word.pinyin).font(.system(.largeTitle, design: .serif))
                ListenButton(pinyin: word.pinyin) { noVoice = !speech.play(word.chinese) }
            }
            Text(word.english).font(.title2).foregroundStyle(.secondary)
                .multilineTextAlignment(alignment == .center ? .center : .leading)
            if let sentence = word.sentence {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Example sentence")
                        .font(.system(.title3, design: .serif).bold())
                        .accessibilityAddTraits(.isHeader)
                    VStack(alignment: .leading) {
                        Text(sentence.chinese).font(.title3)
                        Text(sentence.pinyin).font(.system(.body, design: .serif))
                        Text(sentence.english).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

/// The full lesson behind a card. A link builds its destination right away and a lesson's stroke geometry is
/// costly, so this wrapper puts the lesson off until it is pushed.
private struct CharacterLessonView: View {
    let lesson: Lesson

    var body: some View {
        LessonView(lesson: lesson)
            .navigationTitle("Hanzi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { BookmarkButton(spelling: lesson.character) }
            }
    }
}
