// SPDX-License-Identifier: MPL-2.0

import CoreGraphics
import Foundation
@testable import Meiri_Hanzi
import SwiftUI
import Testing

struct StrokeBookTests {
    @Test func intermediateRevealStaysInsideItsOutline() throws {
        let outline = Path(CGRect(x: 200, y: 300, width: 150, height: 60))
        let median = [CGPoint(x: 220, y: 330), CGPoint(x: 320, y: 330)]
        let stroke = try #require(StrokeBook.Stroke(outline: outline, median: median))
        let ink = stroke.revealedInk(at: 0.5)
        #expect(!ink.cgPath.isEmpty)
        #expect(!outline.subtracting(ink).cgPath.isEmpty)
        #expect(ink.subtracting(outline).cgPath.isEmpty)
    }

    @Test(arguments: [("读", 5), ("海", 7)])
    func shortStrokeStartsWithOnlyALittleInk(character: String, index: Int) throws {
        let stroke = try #require(StrokeBook.shared).strokes(for: character)[index]
        #expect(coverage(of: stroke, at: 0.02) < 0.1)
        #expect((0.2 ... 0.8).contains(coverage(of: stroke, at: 0.5)))
    }

    @Test func hookedStrokeReachesTheTurnThenCoversTheOutline() throws {
        let stroke = try #require(StrokeBook.shared).strokes(for: "低")[3]
        let turn = CGPoint(x: 398, y: 825)
        let tip = CGPoint(x: 588, y: 650)
        try #require(stroke.outline.contains(turn) && stroke.outline.contains(tip))
        let early = stroke.revealedInk(at: 0.3)
        #expect(!early.contains(turn))
        #expect(!early.contains(tip))
        let aroundTurn = stroke.revealedInk(at: 0.83)
        #expect(aroundTurn.contains(turn))
        #expect(!aroundTurn.contains(tip))
        #expect(coverage(of: stroke, at: 0.9999) > 0.995)
    }

    @Test func reversingTheMedianReversesTheInkFront() throws {
        let forward = try #require(StrokeBook.shared).strokes(for: "读")[5]
        let reversed = try #require(StrokeBook.Stroke(outline: forward.outline, median: forward.median.reversed()))
        let start = try #require(forward.median.first)
        let end = try #require(forward.median.last)
        try #require(forward.outline.contains(start) && forward.outline.contains(end))
        #expect(forward.revealedInk(at: 0.4).contains(start))
        #expect(!forward.revealedInk(at: 0.4).contains(end))
        #expect(reversed.revealedInk(at: 0.4).contains(end))
        #expect(!reversed.revealedInk(at: 0.4).contains(start))
    }

    @Test(arguments: [("水", 1, 3), ("冬", 1, 4), ("路", 8, 3)])
    func returningStrokePaintsStartBendAndTipInOrder(character: String, index: Int, bendIndex: Int) throws {
        let stroke = try #require(StrokeBook.shared).strokes(for: character)[index]
        let points = try [stroke.median[0], stroke.median[bendIndex], #require(stroke.median.last)]
        try #require(points.allSatisfy { stroke.outline.contains($0) })
        var firstPaint: [Int?] = [nil, nil, nil]
        for frame in 1 ... 200 {
            let ink = stroke.revealedInk(at: Double(frame) / 200)
            for index in points.indices where firstPaint[index] == nil && ink.contains(points[index]) {
                firstPaint[index] = frame
            }
        }
        let start = try #require(firstPaint[0])
        let bend = try #require(firstPaint[1])
        let tip = try #require(firstPaint[2])
        #expect(start < bend)
        #expect(bend < tip)
    }

    private func coverage(of stroke: StrokeBook.Stroke, at progress: Double) -> Double {
        let bounds = stroke.outline.boundingRect
        let ink = stroke.revealedInk(at: progress)
        var painted = 0
        var total = 0
        for x in stride(from: bounds.minX + 0.5, to: bounds.maxX, by: 2) {
            for y in stride(from: bounds.minY + 0.5, to: bounds.maxY, by: 2) {
                let point = CGPoint(x: x, y: y)
                guard stroke.outline.contains(point) else { continue }
                total += 1
                if ink.contains(point) { painted += 1 }
            }
        }
        return Double(painted) / Double(total)
    }

    @Test func mediansRunFromStartToFinish() throws {
        let strokes = try #require(StrokeBook.shared).strokes(for: "上")
        try #require(strokes.count == 3)
        // Vertical stroke drawn top to bottom.
        #expect(strokes[0].median.first == CGPoint(x: 446, y: 119))
        #expect(strokes[0].median.last == CGPoint(x: 472, y: 764))
        // Long horizontal stroke drawn left to right.
        #expect(strokes[2].median.first == CGPoint(x: 134, y: 808))
        #expect(strokes[2].median.last == CGPoint(x: 932, y: 801))
    }

    @Test(arguments: [
        (#"[[[0, 0], [100, 0]]]"#, 1),
        (#"[[[0, 50], [120, 50]]]"#, 1),
        (#"[[[900, 850], [950, 900]]]"#, 0),
        (#"[[[10, 70], [20, 80]]]"#, 0),
        (#"[[[0, 0]]]"#, 0),
        (#"[[[10, 10], [10, 10]]]"#, 0),
        (#"[[[0], [100, 0]]]"#, 0),
        (#"[[[0, 0], [1025, 0]]]"#, 0),
        (#"[[[0, 0], [0, -125]]]"#, 0),
        (#"[[[0, 0], [1e100, 0]]]"#, 0),
        (#"[]"#, 0),
        (#"[[[0, 0], [100, 0]], [[0, 0], [0, 100]]]"#, 0),
    ])
    func rejectsBadMedians(medians: String, expected: Int) throws {
        let json = #"{"notice": "", "strokes": {"一": ["M 0 0 L 100 0 L 100 100 Z"]}, "medians": {"一": \#(medians)}}"#
        let book = try JSONDecoder().decode(StrokeBook.self, from: Data(json.utf8))
        #expect(book.strokes(for: "一").count == expected)
    }

    @Test func rejectsMedianWithExcessiveResamplingWork() {
        let median = (0 ..< 12).map { $0.isMultiple(of: 2) ? [0.0, 0.0] : [1024.0, 0.0] }
        let book = StrokeBook(notice: "", strokes: ["一": ["M 0 0 L 1024 0 L 1024 100 Z"]], medians: ["一": [median]])
        #expect(book.strokes(for: "一").isEmpty)
    }

    @Test func missingMediansFallBack() throws {
        let json = #"{"notice": "", "strokes": {"一": ["M 0 0 L 100 0 Z"]}, "medians": {}}"#
        let book = try JSONDecoder().decode(StrokeBook.self, from: Data(json.utf8))
        #expect(book.strokes(for: "一").isEmpty)
    }
}
