// SPDX-License-Identifier: MPL-2.0

enum StrokeSpeed: String, CaseIterable {
    case slow, normal, fast

    /// Seconds to draw one stroke.
    var duration: Double {
        switch self {
        case .slow: 1.2
        case .normal: 0.8
        case .fast: 0.5
        }
    }
}

/// Where a handwriting demonstration is: how many strokes are drawn and how
/// far the active one has travelled along its median.
struct StrokePlayback {
    static let speedKey = "strokeSpeed"
    static let autoPlayKey = "strokeAutoPlay"

    let strokeCount: Int
    /// Strokes fully drawn, from 0 to `strokeCount`.
    private(set) var shown: Int
    /// Share of stroke number `shown` that is drawn, from 0 up to 1.
    private(set) var progress = 0.0
    private(set) var playing: Bool
    /// Reduce Motion: show strokes only once they are complete.
    var discrete: Bool

    init(strokeCount: Int, autoPlay: Bool, reduceMotion: Bool) {
        self.strokeCount = strokeCount
        discrete = reduceMotion
        playing = autoPlay && !reduceMotion
        shown = playing ? 0 : strokeCount
    }

    var isComplete: Bool { shown == strokeCount }

    var visibleProgress: Double { discrete ? 0 : progress }

    /// Index of the red stroke, if any.
    var highlighted: Int? {
        if visibleProgress > 0 { return shown }
        return shown > 0 && shown < strokeCount ? shown - 1 : nil
    }

    /// One-based stroke number for the label.
    var currentStroke: Int { visibleProgress > 0 ? shown + 1 : shown }

    var canStepBackward: Bool { shown > 0 || visibleProgress > 0 }

    mutating func togglePlay() {
        if isComplete {
            shown = 0
            progress = 0
            playing = true
        } else {
            playing.toggle()
        }
    }

    mutating func stepForward() {
        shown = min(shown + 1, strokeCount)
        progress = 0
        playing = false
    }

    mutating func stepBackward() {
        if visibleProgress == 0 { shown = max(shown - 1, 0) }
        progress = 0
        playing = false
    }

    /// Moves the pen along by `seconds` of active playback.
    mutating func advance(by seconds: Double, speed: StrokeSpeed) {
        guard playing else { return }
        progress += seconds / speed.duration
        while progress >= 1 {
            shown += 1
            progress -= 1
            if shown == strokeCount {
                progress = 0
                playing = false
                return
            }
        }
    }
}
