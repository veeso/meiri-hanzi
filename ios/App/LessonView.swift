import SwiftUI

struct LessonView: View {
    let lesson: Lesson
    /// The date and collection of a lesson opened from the daily schedule.
    private let day: DailyLesson?
    @State private var speech = ReadingSpeech()
    @State private var noVoice = false
    @State private var split = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(day: DailyLesson) {
        lesson = day.lesson
        self.day = day
    }

    init(lesson: Lesson) {
        self.lesson = lesson
        day = nil
    }

    /// Put the listen button under its pinyin once the text is too large to share a row.
    private func readingRow(alignment: HorizontalAlignment, @ViewBuilder content: () -> some View) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: alignment))
            : AnyLayout(HStackLayout())
        return layout(content)
    }

    /// Landscape windows, such as a rotated iPhone or the open iPhone Duo, show two columns.
    static func isSplit(_ size: CGSize) -> Bool {
        size.width > size.height
    }

    var body: some View {
        Group {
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
        .onDisappear { speech.stop() }
        .alert("Mandarin voice unavailable", isPresented: $noVoice) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("In Settings, open Accessibility > Spoken Content > Voices > Chinese (China mainland) and download a voice. Then try again.")
        }
    }

    private func writing(gridWidth: CGFloat) -> some View {
        VStack(spacing: 24) {
            if let day {
                Text(day.date, format: .dateTime.weekday(.wide).month(.wide).day())
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            StrokePlayer(character: lesson.character, gridWidth: gridWidth)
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
            readingRow(alignment: alignment) {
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
                        readingRow(alignment: .leading) {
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
                        VStack(alignment: .leading) {
                            Text(word.chinese).font(.title2)
                            Text("\(Text(word.pinyin).font(.system(.body, design: .serif)))  \(Text(word.english).foregroundStyle(.secondary))")
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("commonWord")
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

    private func listenButton(for reading: Lesson.Reading) -> some View {
        Button("Listen to \(reading.pinyin)", systemImage: "speaker.wave.2.fill") {
            noVoice = !speech.play(reading, of: lesson.character)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.bordered)
        .buttonBorderShape(.circle)
        .controlSize(.large)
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
    @State private var playback: StrokePlayback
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
    private static func effectiveReduceMotion(_ systemValue: Bool) -> Bool {
        #if DEBUG
            return testReduceMotion ?? systemValue
        #else
            return systemValue
        #endif
    }

    init(character: String, gridWidth: CGFloat) {
        self.character = character
        self.gridWidth = gridWidth
        strokes = StrokeBook.shared?.strokes(for: character) ?? []
        _playback = State(initialValue: StrokePlayback(
            strokeCount: strokes.count,
            autoPlay: UserDefaults.standard.bool(forKey: StrokePlayback.autoPlayKey),
            reduceMotion: Self.effectiveReduceMotion(UIAccessibility.isReduceMotionEnabled)
        ))
    }

    var body: some View {
        if strokes.isEmpty {
            Text(character).font(.system(size: 144))
            Text("Stroke order unavailable")
        } else {
            VStack(spacing: 18) {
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
                        if index < playback.shown {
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
                if phase != .active { pause() }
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
            .onDisappear { pause() }
        }
    }

    private func advance(by seconds: Double) {
        playback.advance(by: seconds, speed: speed)
    }

    private func pause() {
        if playback.playing { playback.togglePlay() }
    }

    private var playTitle: LocalizedStringKey {
        playback.playing ? "Pause" : playback.isComplete ? "Replay stroke order" : "Play stroke order"
    }

    private var playIcon: String {
        playback.playing ? "pause.fill" : playback.isComplete ? "arrow.counterclockwise" : "play.fill"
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
