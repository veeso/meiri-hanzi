// SPDX-License-Identifier: MPL-2.0

import SwiftUI

extension StrokePlayback {
    mutating func pause() {
        if playing { togglePlay() }
    }
}

struct StrokePlayer: View {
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
    static func effectiveReduceMotion(_ systemValue: Bool) -> Bool {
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

private struct StrokeButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(minWidth: 48, minHeight: 48)
            .contentShape(Circle())
            .opacity(enabled ? (configuration.isPressed ? 0.5 : 1) : 0.3)
    }
}
