// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import WidgetKit

/// The small Home Screen widget: today's character on rice paper with the 每日汉字 seal.
struct PaperView: View {
    let entry: DailyLesson
    @Environment(\.widgetRenderingMode) private var renderingMode

    private var ink: Color { renderingMode == .fullColor ? .ink : .primary }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                character
                Spacer()
                seal
            }
            Spacer(minLength: 0)
            Text(entry.lesson.pinyin)
                .font(.system(size: 18, design: .serif).italic())
                .foregroundStyle(ink)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(entry.lesson.gloss)
                .font(.system(size: 13))
                .foregroundStyle(ink.opacity(0.72))
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .containerBackground(Color.paper, for: .widget)
        .widgetURL(DailyLesson.homeURL)
        .accessibilityElement(children: .combine)
    }

    /// Kaiti outlines when the lesson has them; bold text otherwise.
    @ViewBuilder private var character: some View {
        let size = 64.0
        if let outline = Glyph.bundled.flatMap({ Glyph.outline(of: entry.lesson.character, in: $0) }) {
            outline
                .applying(CGAffineTransform(scaleX: size / 1024, y: size / 1024))
                .fill(ink)
                .frame(width: size, height: size)
                .accessibilityLabel(entry.lesson.character)
        } else {
            Text(entry.lesson.character)
                .font(.system(size: 56, weight: .bold))
                .foregroundStyle(ink)
                .frame(minWidth: size, minHeight: size, alignment: .leading)
        }
    }

    private var seal: some View {
        Text("每日\n汉字")
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .frame(width: 26, height: 26)
            .background(Color.vermilion, in: RoundedRectangle(cornerRadius: 6))
            .widgetAccentable()
            .accessibilityHidden(true)
    }
}
