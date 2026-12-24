// SPDX-License-Identifier: MPL-2.0

import CoreGraphics

/// One attempt at writing a character from memory, a stroke at a time.
struct WritingPractice {
    let strokes: [StrokeBook.Stroke]
    private(set) var written = 0

    var complete: Bool {
        written == strokes.count
    }

    /// Accepts `points`, in the canvas's 1024-unit coordinates, if they follow the next stroke.
    mutating func submit(_ points: [CGPoint]) -> Bool {
        guard !complete, matches(points) else { return false }
        written += 1
        return true
    }

    mutating func restart() {
        written = 0
    }

    /// Compares a trace with the next median where each lies. The limits allow for a
    /// fingertip, which lands tens of units off and overshoots, as recorded on an iPhone.
    private func matches(_ points: [CGPoint]) -> Bool {
        guard points.allSatisfy({ $0.x.isFinite && $0.y.isFinite }) else { return false }
        let trace = Self.withoutRepeats(points)
        let reference = Self.withoutRepeats(strokes[written].median)
        let drawn = Self.length(trace)
        let expected = Self.length(reference)
        // A dot is only a few points long on screen, but a jittering tap is shorter still.
        guard expected > 0, drawn >= max(0.6 * expected - 20, 25), drawn <= 1.6 * expected + 60 else { return false }

        let a = Self.resample(trace, count: 25)
        let b = Self.resample(reference, count: 25)
        let mean = Self.meanDistance(a, b)
        guard Self.distance(a[0], b[0]) <= 170, Self.distance(a[24], b[24]) <= 170, mean <= 110 else { return false }

        // Where the stroke turns, the trace has to turn the same way. A Z turns both
        // ways about equally, so look for the turn on the median's side only.
        let turn = Self.bends(b).max { abs($0) < abs($1) } ?? 0
        guard abs(turn) <= 60 || Self.bends(a).contains(where: { $0 / turn >= 0.4 }) else { return false }

        // Within 60 degrees on average. Short strokes pass the distance limits at any
        // angle, and the average keeps a hook's short return from deciding.
        let agreement = zip(Self.directions(a), Self.directions(b)).reduce(0) { $0 + $1.0.dx * $1.1.dx + $1.0.dy * $1.1.dy }
        guard agreement >= 0.5 * CGFloat(a.count - 1) else { return false }

        // Limits this wide reach neighboring strokes, so none of those may fit clearly better.
        return strokes.indices.allSatisfy { index in
            index == written
                || Self.meanDistance(a, Self.resample(Self.withoutRepeats(strokes[index].median), count: 25)) >= mean - 25
        }
    }

    private static func meanDistance(_ a: [CGPoint], _ b: [CGPoint]) -> CGFloat {
        zip(a, b).reduce(0) { $0 + distance($1.0, $1.1) } / CGFloat(a.count)
    }

    /// Signed distances of the points from the straight line between the ends.
    private static func bends(_ points: [CGPoint]) -> [CGFloat] {
        let start = points[0], end = points[points.count - 1]
        let span = distance(start, end)
        guard span > 0 else { return [] }
        return points.map { (($0.x - start.x) * (end.y - start.y) - ($0.y - start.y) * (end.x - start.x)) / span }
    }

    private static func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        hypot(b.x - a.x, b.y - a.y)
    }

    private static func withoutRepeats(_ points: [CGPoint]) -> [CGPoint] {
        points.reduce(into: []) { kept, point in
            if kept.last != point { kept.append(point) }
        }
    }

    private static func length(_ points: [CGPoint]) -> CGFloat {
        zip(points, points.dropFirst()).reduce(0) { $0 + distance($1.0, $1.1) }
    }

    /// Places `count` points at equal arc lengths, keeping both endpoints.
    private static func resample(_ points: [CGPoint], count: Int) -> [CGPoint] {
        let step = length(points) / CGFloat(count - 1)
        var result: [CGPoint] = []
        var segment = 0
        var travelled: CGFloat = 0
        for index in 0 ..< count - 1 {
            let target = CGFloat(index) * step
            while segment < points.count - 2, travelled + distance(points[segment], points[segment + 1]) < target {
                travelled += distance(points[segment], points[segment + 1])
                segment += 1
            }
            let a = points[segment], b = points[segment + 1]
            let share = min(1, (target - travelled) / distance(a, b))
            result.append(CGPoint(x: a.x + (b.x - a.x) * share, y: a.y + (b.y - a.y) * share))
        }
        result.append(points[points.count - 1])
        return result
    }

    /// Unit vectors between neighbors, or zero where they coincide.
    private static func directions(_ points: [CGPoint]) -> [CGVector] {
        zip(points, points.dropFirst()).map { a, b in
            let size = distance(a, b)
            return size > 0 ? CGVector(dx: (b.x - a.x) / size, dy: (b.y - a.y) / size) : .zero
        }
    }
}
