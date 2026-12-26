// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// Takes one trace at a time over the practice square and shows what happens to it.
struct WritingSurface: View {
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
