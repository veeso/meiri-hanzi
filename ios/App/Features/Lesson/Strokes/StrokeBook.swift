// SPDX-License-Identifier: MPL-2.0

import SwiftUI

struct StrokeBook: Decodable {
    let notice: String
    let strokes: [String: [String]]
    let medians: [String: [[[Double]]]]

    /// An outline paired with the median a pen follows to draw it.
    struct Stroke {
        let outline: Path
        let median: [CGPoint]
        private let reveal: StrokeReveal

        init?(outline: Path, median: [CGPoint]) {
            guard let reveal = StrokeReveal(outline: outline, median: median) else { return nil }
            self.outline = outline
            self.median = median
            self.reveal = reveal
        }

        func revealedInk(at progress: Double) -> Path {
            reveal.ink(at: progress)
        }
    }

    static let shared: StrokeBook? = {
        guard let url = Bundle.main.url(forResource: "strokes", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(StrokeBook.self, from: data)
    }()

    /// Returns no strokes unless every outline and median is usable.
    func strokes(for character: String) -> [Stroke] {
        guard let outlines = strokes[character], let lines = medians[character],
              lines.count == outlines.count else { return [] }
        let outlinePaths = outlines.compactMap(Glyph.path)
        let medianPoints = lines.compactMap(Self.points)
        guard outlinePaths.count == outlines.count, medianPoints.count == lines.count else { return [] }
        let parsed = zip(outlinePaths, medianPoints).compactMap { Stroke(outline: $0, median: $1) }
        return parsed.count == outlines.count ? parsed : []
    }

    /// Medians use the same upward-positive Y as outlines.
    private static func points(_ median: [[Double]]) -> [CGPoint]? {
        let points = median.compactMap { pair -> CGPoint? in
            guard pair.count == 2 else { return nil }
            let x = pair[0], y = 900 - pair[1]
            guard (0 ... 1024).contains(x), (0 ... 1024).contains(y) else { return nil }
            return CGPoint(x: x, y: y)
        }
        return points.count == median.count ? points : nil
    }
}
