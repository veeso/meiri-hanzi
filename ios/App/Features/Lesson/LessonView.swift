// SPDX-License-Identifier: MPL-2.0

import MeiriHanziCore
import SwiftUI

struct LessonView: View {
    let lesson: Lesson
    /// The date and collection of a lesson opened from the daily schedule.
    private let day: DailyLesson?
    private let strokes: [StrokeBook.Stroke]
    // Owned here so that rotating, which swaps the layout below, keeps them.
    @State private var playback: StrokePlayback
    @State private var practice: WritingPractice?
    @State private var showGuides = true
    @State private var speech = ReadingSpeech()
    @State private var noVoice = false
    @State private var split = false
    @Environment(\.lessonSchedule) private var schedule

    init(lesson: Lesson, day: DailyLesson? = nil) {
        self.lesson = lesson
        self.day = day
        strokes = StrokeBook.shared?.strokes(for: lesson.character) ?? []
        _playback = State(initialValue: StrokePlayback(
            strokeCount: strokes.count,
            autoPlay: UserDefaults.standard.bool(forKey: StrokePlayback.autoPlayKey),
            reduceMotion: StrokePlayer.effectiveReduceMotion(UIAccessibility.isReduceMotionEnabled)
        ))
    }

    /// Landscape windows, such as a rotated iPhone or the open iPhone Duo, show two columns.
    static func isSplit(_ size: CGSize) -> Bool {
        size.width > size.height
    }

    var body: some View {
        // Unlike a Group, the stack stays put while its layouts swap, so `onDisappear` means leaving.
        ZStack {
            if split {
                HStack(spacing: 0) {
                    GeometryReader { proxy in
                        ScrollView {
                            // Keep the date and the whole grid on screen in a short landscape window.
                            writing(gridWidth: min(360, max(150, proxy.size.height - 100)))
                                .frame(maxWidth: .infinity)
                                .padding()
                        }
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
                        writing(gridWidth: 290)
                        details(alignment: .center)
                    }
                    .frame(maxWidth: 600)
                    .frame(maxWidth: .infinity)
                    .padding()
                }
            }
        }
        .onGeometryChange(for: Bool.self) { Self.isSplit($0.size) } action: { split = $0 }
        .background(Color(uiColor: .systemGroupedBackground))
        .onDisappear {
            speech.stop()
            playback.pause()
        }
        .mandarinVoiceAlert(isPresented: $noVoice)
    }

    private func writing(gridWidth: CGFloat) -> some View {
        VStack(spacing: 24) {
            if let day {
                Text(day.date, format: .dateTime.weekday(.wide).month(.wide).day())
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            StrokePlayer(character: lesson.character, gridWidth: gridWidth, strokes: strokes,
                         playback: $playback, practice: $practice, showGuides: $showGuides)
        }
    }

    private func details(alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 24) {
            if let day {
                Text(day.collectionName)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: Capsule())
                    .accessibilityIdentifier("lessonCollection")
            }
            ReadingRow(alignment: alignment) {
                Text(lesson.pinyin).font(.system(.largeTitle, design: .serif))
                if let primary = lesson.readings.first {
                    listenButton(for: primary)
                }
            }
            Text(lesson.gloss).font(.title2).foregroundStyle(.secondary)
                .multilineTextAlignment(alignment == .center ? .center : .leading)
            if lesson.readings.count > 1 {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Other readings").sectionHeader()
                    ForEach(Array(lesson.readings.dropFirst()), id: \.pinyin) { reading in
                        ReadingRow(alignment: .leading) {
                            VStack(alignment: .leading) {
                                Text(reading.pinyin).font(.system(.title2, design: .serif))
                                Text(reading.meanings.joined(separator: "; ")).foregroundStyle(.secondary)
                            }
                            listenButton(for: reading)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if !lesson.words.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Common words").sectionHeader()
                    ForEach(Array(lesson.words.enumerated()), id: \.offset) { _, word in
                        commonWord(word)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let sentence = lesson.sentence {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Example sentence").sectionHeader()
                    VStack(alignment: .leading) {
                        Text(sentence.chinese).font(.title3)
                        Text(sentence.pinyin).font(.system(.body, design: .serif))
                        Text(sentence.english).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("exampleSentence")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// A common word opens its word lesson when the catalog has one.
    @ViewBuilder private func commonWord(_ word: Lesson.Example) -> some View {
        let text = VStack(alignment: .leading) {
            Text(word.chinese).font(.title2)
            Text("\(Text(word.pinyin).font(.system(.body, design: .serif)))  \(Text(word.english).foregroundStyle(.secondary))")
        }
        if let entry = schedule.catalog.word(for: word.chinese) {
            NavigationLink {
                WordLessonView(word: entry)
                    .navigationTitle("Word")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) { BookmarkButton(spelling: entry.chinese) }
                    }
            } label: {
                HStack {
                    text.multilineTextAlignment(.leading)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("commonWord")
        } else {
            text
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("commonWord")
        }
    }

    private func listenButton(for reading: Lesson.Reading) -> some View {
        ListenButton(pinyin: reading.pinyin) {
            noVoice = !speech.play(reading, of: lesson.character)
        }
    }
}

private extension Text {
    func sectionHeader() -> some View {
        font(.system(.title3, design: .serif).bold()).accessibilityAddTraits(.isHeader)
    }
}
