// SPDX-License-Identifier: MPL-2.0

import CoreGraphics
import Foundation
@testable import Meiri_Hanzi
@testable import MeiriHanziCore
import Testing

struct GlyphTests {
    /// 行 is on the last line and has two strokes, so a lookup that stops at
    /// the first line or keeps only one stroke fails.
    private let file = Data("""
    # notice mentioning 行
    山\tM 0 0 L 10 0 L 10 10 Z
    行\tM 0 0 L 1 0 L 1 1 Z\tM 5 5 L 6 5 L 6 6 Z

    """.utf8)

    @Test func combinesEveryStrokeOfTheMatchingLine() throws {
        let outline = try #require(Glyph.outline(of: "行", in: file))
        // Outlines use upward-positive Y, so y = 900 - y.
        #expect(outline.boundingRect == CGRect(x: 0, y: 894, width: 6, height: 6))
    }

    @Test(arguments: ["水", "#", ""])
    func unknownCharacterHasNoOutline(character: String) {
        #expect(Glyph.outline(of: character, in: file) == nil)
    }

    @Test func malformedStrokeFallsBackToText() {
        let broken = Data("行\tM 0 0 L 1 0 Z\tM 5 X\n".utf8)
        #expect(Glyph.outline(of: "行", in: broken) == nil)
    }

    @Test func everyBundledLessonHasAWidgetOutline() throws {
        let url = try #require(Bundle(for: GlyphBundleMarker.self).url(forResource: "glyphs", withExtension: "txt"))
        let data = try Data(contentsOf: url, options: .alwaysMapped)
        let missing = Schedule.shared.catalog.lessons.map(\.character).filter { Glyph.outline(of: $0, in: data) == nil }
        #expect(missing.isEmpty, "\(missing.prefix(10))")
    }
}

private final class GlyphBundleMarker {}
