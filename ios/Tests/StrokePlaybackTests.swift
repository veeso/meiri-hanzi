// SPDX-License-Identifier: MPL-2.0

@testable import Meiri_Hanzi
import Testing

struct StrokePlaybackTests {
    /// Playing, half way through the second stroke.
    func midSecondStroke() -> StrokePlayback {
        var playback = StrokePlayback(strokeCount: 3, autoPlay: true, reduceMotion: false)
        playback.advance(by: 1.2, speed: .normal)
        return playback
    }

    @Test(arguments: [(false, false, 3, false), (true, false, 0, true), (true, true, 3, false)])
    func startState(autoPlay: Bool, reduceMotion: Bool, shown: Int, playing: Bool) {
        let playback = StrokePlayback(strokeCount: 3, autoPlay: autoPlay, reduceMotion: reduceMotion)
        #expect(playback.shown == shown)
        #expect(playback.playing == playing)
        #expect(playback.highlighted == nil)
    }

    @Test func drawsActiveStrokeFromStartToFinish() {
        var playback = StrokePlayback(strokeCount: 3, autoPlay: true, reduceMotion: false)
        playback.advance(by: 0.4, speed: .normal)
        #expect(playback.shown == 0)
        #expect(playback.progress == 0.5)
        #expect(playback.highlighted == 0)
        #expect(playback.currentStroke == 1)
        playback.advance(by: 0.6, speed: .normal)
        #expect(playback.shown == 1)
        #expect(abs(playback.progress - 0.25) < 1e-9)
        #expect(playback.highlighted == 1)
    }

    @Test func finishesWithoutHighlight() {
        var playback = midSecondStroke()
        playback.advance(by: 10, speed: .normal)
        #expect(playback.isComplete)
        #expect(playback.progress == 0)
        #expect(!playback.playing)
        #expect(playback.highlighted == nil)
    }

    @Test func pauseHoldsPosition() {
        var playback = midSecondStroke()
        playback.togglePlay()
        playback.advance(by: 5, speed: .normal)
        #expect(!playback.playing)
        #expect(playback.shown == 1)
        #expect(abs(playback.progress - 0.5) < 1e-9)
        playback.togglePlay()
        #expect(playback.playing)
        #expect(abs(playback.progress - 0.5) < 1e-9)
    }

    @Test(arguments: [(StrokeSpeed.slow, 1.2), (.normal, 0.8), (.fast, 0.5)])
    func speedSetsStrokeDuration(speed: StrokeSpeed, seconds: Double) {
        #expect(speed.duration == seconds)
        var playback = StrokePlayback(strokeCount: 3, autoPlay: true, reduceMotion: false)
        playback.advance(by: seconds / 2, speed: speed)
        #expect(abs(playback.progress - 0.5) < 1e-9)
    }

    @Test func stepForwardFinishesActiveStroke() {
        var playback = midSecondStroke()
        playback.stepForward()
        #expect(playback.shown == 2)
        #expect(playback.progress == 0)
        #expect(!playback.playing)
        #expect(playback.highlighted == 1)
        playback.stepForward()
        playback.stepForward()
        #expect(playback.shown == 3)
        #expect(playback.highlighted == nil)
    }

    @Test func stepBackwardStopsAtStrokeBoundary() {
        var playback = midSecondStroke()
        playback.stepBackward()
        #expect(playback.shown == 1)
        #expect(playback.progress == 0)
        #expect(!playback.playing)
        #expect(playback.highlighted == 0)
        playback.stepBackward()
        #expect(playback.shown == 0)
        #expect(!playback.canStepBackward)
        playback.stepBackward()
        #expect(playback.shown == 0)
    }

    @Test func playAfterCompletionReplays() {
        var playback = StrokePlayback(strokeCount: 3, autoPlay: false, reduceMotion: false)
        playback.togglePlay()
        #expect(playback.shown == 0)
        #expect(playback.progress == 0)
        #expect(playback.playing)
    }

    @Test func discreteModeShowsWholeStrokes() {
        var playback = midSecondStroke()
        playback.discrete = true
        #expect(playback.visibleProgress == 0)
        #expect(playback.highlighted == 0)
        #expect(playback.currentStroke == 1)
    }

    @Test func previousUsesTheVisibleBoundaryInDiscreteMode() {
        var playback = StrokePlayback(strokeCount: 3, autoPlay: true, reduceMotion: true)
        playback.togglePlay()
        playback.advance(by: 0.4, speed: .normal)
        #expect(!playback.canStepBackward)

        playback.advance(by: 0.8, speed: .normal)
        #expect(playback.currentStroke == 1)
        #expect(playback.canStepBackward)
        playback.stepBackward()
        #expect(playback.currentStroke == 0)
        #expect(playback.highlighted == nil)
        #expect(!playback.playing)

        playback.togglePlay()
        playback.advance(by: 0.4, speed: .normal)
        #expect(playback.currentStroke == 0)
    }
}
