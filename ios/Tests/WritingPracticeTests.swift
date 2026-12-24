// SPDX-License-Identifier: MPL-2.0

import CoreGraphics
@testable import Meiri_Hanzi
import Testing

struct WritingPracticeTests {
    @Test func toleratesAnUnevenLineButRejectsBadAttempts() throws {
        let strokes = try #require(StrokeBook.shared).strokes(for: "一")
        var practice = WritingPractice(strokes: strokes)
        let start = CGPoint(x: 130, y: 510)
        let end = CGPoint(x: 910, y: 490)
        let middle = CGPoint(x: 510, y: 475)
        let invalid: [[CGPoint]] = [
            [], [start], [start, start], [end, start], [start, middle],
            [middle, end], [start, CGPoint(x: 510, y: 780), end],
            [start, end, start, end], [start, CGPoint(x: CGFloat.nan, y: 0), end],
            [CGPoint(x: 130, y: 330), CGPoint(x: 910, y: 310)],
        ]
        for trace in invalid {
            #expect(practice.submit(trace) == false)
            #expect(practice.written == 0)
        }
        #expect(practice.submit([start, start, CGPoint(x: 270, y: 525), middle, end]) == true)
        #expect(practice.complete)
        #expect(practice.submit([start, end]) == false)
        #expect(practice.written == 1)
    }

    @Test func requiresHorizontalBeforeVerticalAndCanRestart() throws {
        let strokes = try #require(StrokeBook.shared).strokes(for: "十")
        try #require(strokes.count == 2)
        var practice = WritingPractice(strokes: strokes)
        #expect(practice.submit(strokes[1].median) == false)
        #expect(practice.submit(strokes[0].median) == true)
        #expect(practice.submit(strokes[0].median) == false)
        #expect(practice.written == 1)
        #expect(practice.submit(strokes[1].median) == true)
        #expect(practice.complete)
        practice.restart()
        #expect(!practice.complete)
        #expect(practice.written == 0)
        #expect(practice.submit(strokes[0].median) == true)
    }

    @Test(arguments: [("读", 5), ("低", 3), ("水", 1), ("疆", 0)])
    func checksShortAndTurningPaths(character: String, index: Int) throws {
        let strokes = try #require(StrokeBook.shared).strokes(for: character)
        try #require(strokes.indices.contains(index))
        let stroke = strokes[index]
        var practice = WritingPractice(strokes: [stroke])
        let path = stroke.median
        #expect(practice.submit(Array(path.reversed())) == false)
        if character == "低" || character == "水" {
            let start = try #require(path.first)
            let end = try #require(path.last)
            #expect(practice.submit([start, end]) == false)
        }
        let offset = path.map { CGPoint(x: $0.x + 9, y: $0.y - 7) }
        #expect(practice.submit(offset) == true)
    }

    /// Strokes of 曲 recorded from a finger on an iPhone, by stroke number from zero.
    private static let fingerWriting: [(Int, [(Int, Int)])] = [
        // Offset to the right and started low.
        (0, [(260, 417), (267, 484), (319, 692), (318, 832)]),
        // Left out the small hook at the end.
        (1, [(305, 393), (395, 367), (552, 344), (769, 340), (863, 357), (865, 411), (785, 796), (766, 844)]),
        // Written a little above the guide.
        (2, [(343, 519), (374, 536), (430, 534), (687, 471), (731, 452)]),
        // Overshot the end.
        (2, [(359, 525), (483, 546), (567, 550), (760, 548), (835, 538)]),
        (5, [(252, 787), (292, 798), (398, 796), (846, 720)]),
    ]

    @Test(arguments: fingerWriting)
    func acceptsFingerWriting(index: Int, trace: [(Int, Int)]) throws {
        var practice = try practice("曲", written: index)
        #expect(practice.submit(trace.map { CGPoint(x: $0.0, y: $0.1) }) == true)
    }

    /// Also recorded: the writer expected another stroke of 曲 to come third.
    @Test(arguments: [
        [(385, 193), (414, 352), (417, 723), (425, 742)],
        [(365, 739), (400, 749), (485, 744), (814, 671), (891, 645)],
    ])
    func rejectsAnotherStroke(trace: [(Int, Int)]) throws {
        var practice = try practice("曲", written: 2)
        #expect(practice.submit(trace.map { CGPoint(x: $0.0, y: $0.1) }) == false)
    }

    @Test func rejectsTheNeighboringStrokeAndATap() throws {
        let strokes = try #require(StrokeBook.shared).strokes(for: "旱")
        var practice = try practice("旱", written: 2)
        #expect(practice.submit(strokes[3].median) == false)
        let start = try #require(strokes[2].median.first)
        #expect(practice.submit([start, CGPoint(x: start.x + 6, y: start.y + 4)]) == false)
        #expect(practice.submit(strokes[2].median) == true)
    }

    /// The Z of 讠 turns both ways about equally, so either side can be the farthest.
    @Test func acceptsAStrokeThatTurnsBothWays() throws {
        var practice = try practice("调", written: 1)
        var trace = practice.strokes[1].median
        trace[0].x += 4
        #expect(practice.submit(trace) == true)
    }

    @Test func rejectsAShortStrokeWrittenAlmostUpright() throws {
        var practice = try practice("旱", written: 2)
        let path = practice.strokes[2].median
        let start = try #require(path.first)
        let end = try #require(path.last)
        let centre = CGPoint(x: (start.x + end.x) / 2, y: (start.y + end.y) / 2)
        let turn = CGAffineTransform(translationX: centre.x, y: centre.y)
            .rotated(by: 80 * .pi / 180)
            .translatedBy(x: -centre.x, y: -centre.y)
        #expect(practice.submit(path.map { $0.applying(turn) }) == false)
    }

    /// An attempt with the first `written` strokes already in place.
    private func practice(_ character: String, written: Int) throws -> WritingPractice {
        let strokes = try #require(StrokeBook.shared).strokes(for: character)
        try #require(strokes.count > written)
        var practice = WritingPractice(strokes: strokes)
        for stroke in strokes.prefix(written) {
            let accepted = practice.submit(stroke.median)
            try #require(accepted)
        }
        return practice
    }
}
