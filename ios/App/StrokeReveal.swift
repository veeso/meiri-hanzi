// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// Reveals each pen station's part of the outline with a flat front.
struct StrokeReveal {
    private struct Slice {
        let ink: Path
        let axis: CGAffineTransform
        let bounds: CGRect
    }

    private let slices: [Slice]
    private let length: CGFloat
    private let outline: Path

    init?(outline: Path, median: [CGPoint]) {
        self.outline = outline
        var stations = Array(median.prefix(1))
        for (start, end) in zip(median, median.dropFirst()) where start != end {
            let dx = end.x - start.x, dy = end.y - start.y
            // Keep stations close even on long segments so ownership follows
            // the whole median, not just the sparsely spaced input vertices.
            let stepsNeeded = ceil(hypot(dx, dy) / 24)
            // Cell construction is quadratic in station count. Bound the
            // entire stroke before converting or allocating more stations.
            guard stepsNeeded <= CGFloat(128 - stations.count) else { return nil }
            let steps = max(1, Int(stepsNeeded))
            for step in 1 ... steps {
                let t = CGFloat(step) / CGFloat(steps)
                stations.append(step == steps ? end : CGPoint(x: start.x + t * dx, y: start.y + t * dy))
            }
        }
        guard stations.count > 1 else { return nil }
        // Ownership alone can give ink to stations on a detached median.
        // Test the whole pen line so segments can enter between input points.
        var penLine = Path()
        penLine.addLines(median)
        guard !penLine.lineIntersection(outline).cgPath.isEmpty else { return nil }

        let bounds = outline.cgPath.boundingBoxOfPath.insetBy(dx: -1, dy: -1)
        let corners = [CGPoint(x: bounds.minX, y: bounds.minY), CGPoint(x: bounds.maxX, y: bounds.minY),
                       CGPoint(x: bounds.maxX, y: bounds.maxY), CGPoint(x: bounds.minX, y: bounds.maxY)]
        slices = stations.enumerated().compactMap { index, station in
            var cell = corners
            // Assign ink to its nearest station in space, but reveal the cells
            // in pen order. A returning leg cannot borrow an earlier front.
            for (otherIndex, other) in stations.enumerated() where otherIndex != index {
                if other == station {
                    if otherIndex < index { return nil }
                    continue
                }
                cell = Self.clip(cell, nearerTo: station, than: other)
                guard !cell.isEmpty else { return nil }
            }
            var region = Path()
            region.addLines(cell)
            region.closeSubpath()
            let before = stations[max(index - 1, 0)], after = stations[min(index + 1, stations.count - 1)]
            let dx = after.x - before.x, dy = after.y - before.y
            let magnitude = hypot(dx, dy)
            let axis = magnitude > 0 ? Self.axis(x: dx / magnitude, y: dy / magnitude) : .identity
            let ink = outline.intersection(region).applying(axis)
            guard !ink.isEmpty else { return nil }
            return Slice(ink: ink, axis: axis, bounds: ink.cgPath.boundingBoxOfPath)
        }
        length = slices.reduce(0) { $0 + $1.bounds.width }
    }

    func ink(at progress: Double) -> Path {
        if progress >= 1 { return outline }
        var distance = length * progress
        var result = Path()
        for slice in slices {
            guard distance > 0 else { break }
            let ink = distance >= slice.bounds.width ? slice.ink : slice.ink.intersection(
                Self.prefix(of: slice.bounds, through: slice.bounds.minX + distance)
            )
            result.addPath(ink, transform: slice.axis.inverted())
            distance -= slice.bounds.width
        }
        return result
    }

    private static func axis(x: CGFloat, y: CGFloat) -> CGAffineTransform {
        CGAffineTransform(a: x, b: -y, c: y, d: x, tx: 0, ty: 0)
    }

    private static func prefix(of bounds: CGRect, through x: CGFloat) -> Path {
        let padded = bounds.insetBy(dx: -1, dy: -1)
        guard x > padded.minX else { return Path() }
        return Path(CGRect(x: padded.minX, y: padded.minY, width: x - padded.minX, height: padded.height))
    }

    /// Clips a convex cell against the perpendicular bisector of two stations.
    private static func clip(_ cell: [CGPoint], nearerTo station: CGPoint, than other: CGPoint) -> [CGPoint] {
        let dx = other.x - station.x, dy = other.y - station.y
        let midX = (station.x + other.x) / 2, midY = (station.y + other.y) / 2
        guard var previous = cell.last else { return [] }
        var previousSide = (previous.x - midX) * dx + (previous.y - midY) * dy
        var result: [CGPoint] = []
        for point in cell {
            let side = (point.x - midX) * dx + (point.y - midY) * dy
            if (side > 0) != (previousSide > 0) {
                let t = previousSide / (previousSide - side)
                result.append(CGPoint(x: previous.x + t * (point.x - previous.x), y: previous.y + t * (point.y - previous.y)))
            }
            if side <= 0 { result.append(point) }
            previous = point
            previousSide = side
        }
        return result
    }
}
