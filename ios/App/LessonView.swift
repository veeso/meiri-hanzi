// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The lesson a date of the schedule shows.
struct DailyLessonView: View {
    let day: DailyLesson

    var body: some View {
        switch day.content {
        case let .hanzi(lesson): LessonView(lesson: lesson, day: day)
        case let .word(word): WordLessonView(word: word, day: day)
        }
    }
}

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
        if let entry = schedule.word(for: word.chinese) {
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

/// Pinyin with its listen button, which moves below once the text is too large to share a row.
struct ReadingRow<Content: View>: View {
    let alignment: HorizontalAlignment
    @ViewBuilder let content: Content
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: alignment))
            : AnyLayout(HStackLayout())
        layout { content }
    }
}

struct ListenButton: View {
    let pinyin: String
    let play: () -> Void

    var body: some View {
        Button("Listen to \(pinyin)", systemImage: "speaker.wave.2.fill", action: play)
            .labelStyle(.iconOnly)
            .buttonStyle(.bordered)
            .buttonBorderShape(.circle)
            .controlSize(.large)
    }
}

extension View {
    /// Explains how to get a voice when speech found none.
    func mandarinVoiceAlert(isPresented: Binding<Bool>) -> some View {
        alert("Mandarin voice unavailable", isPresented: isPresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("In Settings, open Accessibility > Spoken Content > Voices > Chinese (China mainland) and download a voice. Then try again.")
        }
    }
}

private extension StrokePlayback {
    mutating func pause() {
        if playing { togglePlay() }
    }
}

private extension Text {
    func sectionHeader() -> some View {
        font(.system(.title3, design: .serif).bold()).accessibilityAddTraits(.isHeader)
    }
}

private struct StrokePlayer: View {
    let character: String
    let gridWidth: CGFloat
    let strokes: [StrokeBook.Stroke]
    @Binding var playback: StrokePlayback
    @Binding var practice: WritingPractice?
    @Binding var showGuides: Bool
    /// Counts restarts, which give the writing surface a clean slate.
    @State private var restarts = 0
    @AppStorage(StrokePlayback.speedKey) private var speed = StrokeSpeed.normal
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.isActivePage) private var isActivePage

    #if DEBUG
        private static let testClockStep = ProcessInfo.processInfo.environment["UITEST_STROKE_CLOCK_STEP"]
            .flatMap(Double.init)
            .flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
        private static let testReduceMotion = ProcessInfo.processInfo.environment["UITEST_REDUCE_MOTION"]
            .flatMap(Int.init)
            .map { $0 == 1 }
    #endif

    /// Apply the same launch override to the initial UIKit value and to live SwiftUI updates.
    fileprivate static func effectiveReduceMotion(_ systemValue: Bool) -> Bool {
        #if DEBUG
            return testReduceMotion ?? systemValue
        #else
            return systemValue
        #endif
    }

    var body: some View {
        if strokes.isEmpty {
            Text(character).font(.system(size: 144))
            Text("Stroke order unavailable")
        } else {
            VStack(spacing: 18) {
                square
                if let practice {
                    practiceControls(practice)
                } else {
                    playbackControls
                }
            }
            #if DEBUG
            .toolbar {
                if isActivePage, let seconds = Self.testClockStep {
                    Button("Advance test clock") { advance(by: seconds) }
                        .accessibilityIdentifier("strokeTestTick")
                }
            }
            #endif
            .onChange(of: Self.effectiveReduceMotion(reduceMotion)) { _, value in playback.discrete = value }
            .onChange(of: scenePhase) { _, phase in
                if phase != .active { playback.pause() }
            }
            .task(id: playback.playing && scenePhase == .active) {
                guard playback.playing, scenePhase == .active else { return }
                #if DEBUG
                    // Opt-in UI tests drive the same playback model without a wall-clock race.
                    if Self.testClockStep != nil { return }
                #endif
                let clock = ContinuousClock()
                var last = clock.now
                while playback.playing {
                    do { try await Task.sleep(for: .milliseconds(16)) }
                    catch { return }
                    guard !Task.isCancelled else { return }
                    let now = clock.now
                    advance(by: (now - last) / .seconds(1))
                    last = now
                }
            }
        }
    }

    private var square: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 1024, y: size.height / 1024)
            var grid = Path()
            for (x, y) in [(0.0, 0.0), (0, 512), (0, 1024), (512, 0)] {
                grid.move(to: CGPoint(x: x, y: y))
                grid.addLine(to: CGPoint(x: 1024 - x, y: 1024 - y))
            }
            context.stroke(grid, with: .color(.secondary.opacity(0.4)), style: StrokeStyle(lineWidth: 3, dash: [16, 16]))
            let faint = Color.secondary.opacity(0.14)
            for (index, stroke) in strokes.enumerated() {
                if let practice {
                    if index < practice.written {
                        context.fill(stroke.outline, with: .color(.primary))
                    } else if showGuides, index == practice.written {
                        // Only the next stroke, edged so that it stands out on its own.
                        context.fill(stroke.outline, with: .color(faint))
                        context.stroke(stroke.outline, with: .color(.secondary.opacity(0.7)), lineWidth: 6)
                    }
                } else if index < playback.shown {
                    context.fill(stroke.outline, with: .color(index == playback.highlighted ? .vermilion : .primary))
                } else if index == playback.shown, playback.visibleProgress > 0 {
                    context.fill(stroke.outline, with: .color(faint))
                    context.fill(stroke.revealedInk(at: playback.visibleProgress), with: .color(.vermilion))
                } else {
                    context.fill(stroke.outline, with: .color(faint))
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: gridWidth)
        .background(Color(uiColor: .systemBackground))
        .overlay(Rectangle().stroke(.secondary.opacity(0.3)))
        .accessibilityLabel(Text(character))
        .accessibilityIdentifier("strokeCanvas")
        // With VoiceOver, a double tap hands touches to the square so that it can be written on.
        .accessibilityDirectTouch(practice != nil, options: .requiresActivation)
        .overlay {
            if practice != nil {
                WritingSurface(practice: $practice, reduceMotion: Self.effectiveReduceMotion(reduceMotion))
                    .id(restarts)
            }
        }
    }

    @ViewBuilder private var playbackControls: some View {
        Text("Stroke \(playback.currentStroke) of \(strokes.count)").font(.subheadline.monospacedDigit())
        HStack(spacing: 30) {
            Button("Previous stroke", systemImage: "backward.end.fill") {
                playback.stepBackward()
            }.disabled(!playback.canStepBackward)
            Button(playTitle, systemImage: playIcon) {
                playback.togglePlay()
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.circle)
            .controlSize(.large)
            Button("Next stroke", systemImage: "forward.end.fill") {
                playback.stepForward()
            }.disabled(playback.isComplete)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(StrokeButtonStyle())
        Button {
            playback.pause()
            showGuides = true
            practice = WritingPractice(strokes: strokes)
        } label: {
            Label("Practice writing", systemImage: "pencil")
                .frame(maxWidth: .infinity, minHeight: 30)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .tint(.vermilion)
        .frame(maxWidth: gridWidth)
    }

    @ViewBuilder private func practiceControls(_ attempt: WritingPractice) -> some View {
        let total = strokes.count
        let noun = total == 1 ? "stroke" : "strokes"
        HStack(spacing: 6) {
            if attempt.complete {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Color.vermilion)
                    .accessibilityHidden(true)
            }
            Text(attempt.complete ? "Complete · \(total) of \(total) \(noun)" : "\(attempt.written) of \(total) \(noun) written")
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("practiceCount")
        }
        .font(.subheadline.monospacedDigit())
        Toggle("Show guides", isOn: $showGuides)
            .tint(.vermilion)
            .frame(maxWidth: gridWidth, minHeight: 44)
        // Large text stacks the buttons rather than truncating them.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { restartAndDone }
            VStack(spacing: 12) { restartAndDone }
        }
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .tint(.vermilion)
        .frame(maxWidth: gridWidth)
    }

    @ViewBuilder private var restartAndDone: some View {
        Button {
            practice?.restart()
            restarts += 1
        } label: {
            Text("Restart").lineLimit(1).frame(maxWidth: .infinity, minHeight: 30)
        }
        .buttonStyle(.bordered)
        Button {
            practice = nil
        } label: {
            Text("Done").lineLimit(1).frame(maxWidth: .infinity, minHeight: 30)
        }
        .buttonStyle(.borderedProminent)
    }

    private func advance(by seconds: Double) {
        playback.advance(by: seconds, speed: speed)
    }

    private var playTitle: LocalizedStringKey {
        playback.playing ? "Pause" : playback.isComplete ? "Replay stroke order" : "Play stroke order"
    }

    private var playIcon: String {
        playback.playing ? "pause.fill" : playback.isComplete ? "arrow.counterclockwise" : "play.fill"
    }
}

/// Takes one trace at a time over the practice square and shows what happens to it.
private struct WritingSurface: View {
    @Binding var practice: WritingPractice?
    let reduceMotion: Bool
    /// The finger's path in the canvas's 1024-unit coordinates.
    @State private var trace: [CGPoint] = []
    /// Set when the finger's current trace no longer counts, so that it is not submitted on lift.
    @State private var discarded = false
    /// The last rejected trace, while it fades.
    @State private var miss: [CGPoint] = []
    @State private var missCount = 0
    @State private var celebrations = 0
    /// Also resets when the system cancels the touch, which `onEnded` never reports.
    @GestureState private var touching = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let pen = StrokeStyle(lineWidth: width * 36 / 1024, lineCap: .round, lineJoin: .round)
            ZStack {
                if !miss.isEmpty {
                    FadingTrace(points: miss, pen: pen)
                        .id(missCount)
                }
                TraceShape(points: trace).stroke(Color.vermilion, style: pen)
                Rectangle()
                    .strokeBorder(Color.vermilion, lineWidth: 4)
                    .phaseAnimator([false, true, false], trigger: celebrations) { view, shown in
                        view.opacity(shown ? 1 : 0)
                    } animation: { _ in
                        .easeInOut(duration: 0.25)
                    }
            }
            .contentShape(Rectangle())
            // Ahead of the scroll views and the History pager, which must not move under a stroke.
            .highPriorityGesture(drawing(scale: 1024 / max(width, 1)))
            .onChange(of: proxy.size) { discard() }
        }
        .clipped()
        .sensoryFeedback(.impact(weight: .light), trigger: missCount)
        .onChange(of: touching) {
            if !touching {
                trace = []
                discarded = false
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { discard() }
        }
        .onDisappear { discard() }
    }

    private func drawing(scale: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($touching) { _, touching, _ in touching = true }
            .onChanged { value in
                guard !discarded, practice?.complete == false else { return }
                if trace.isEmpty { miss = [] }
                trace.append(CGPoint(x: value.location.x * scale, y: value.location.y * scale))
            }
            .onEnded { value in
                if !discarded, !trace.isEmpty {
                    submit(trace + [CGPoint(x: value.location.x * scale, y: value.location.y * scale)])
                }
                trace = []
                discarded = false
            }
    }

    private func submit(_ points: [CGPoint]) {
        if practice?.submit(points) == true {
            guard let practice else { return }
            let total = practice.strokes.count
            let noun = total == 1 ? "stroke" : "strokes"
            if practice.complete, !reduceMotion { celebrations += 1 }
            AccessibilityNotification.Announcement(practice.complete
                ? "Complete, \(total) of \(total) \(noun)"
                : "\(practice.written) of \(total) \(noun) written").post()
        } else {
            missCount += 1
            miss = reduceMotion ? [] : points
            AccessibilityNotification.Announcement("Try again").post()
        }
    }

    private func discard() {
        discarded = touching
        trace = []
        miss = []
    }
}

private struct FadingTrace: View {
    let points: [CGPoint]
    let pen: StrokeStyle
    @State private var faded = false

    var body: some View {
        TraceShape(points: points)
            .stroke(Color.vermilion, style: pen)
            .opacity(faded ? 0 : 1)
            .onAppear {
                withAnimation(.easeOut(duration: 0.25)) { faded = true }
            }
    }
}

private struct TraceShape: Shape {
    /// Positions in the canvas's 1024-unit coordinates.
    let points: [CGPoint]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addLines(points)
        return path.applying(CGAffineTransform(scaleX: rect.width / 1024, y: rect.height / 1024))
    }
}

private struct StrokeButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(minWidth: 48, minHeight: 48)
            .contentShape(Circle())
            .opacity(enabled ? (configuration.isPressed ? 0.5 : 1) : 0.3)
    }
}
