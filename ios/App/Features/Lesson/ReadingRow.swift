// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// Pinyin with its listen button, which moves below once the text is too large to share a row.
struct ReadingRow<Content: View>: View {
    let alignment: HorizontalAlignment
    @ViewBuilder let content: Content
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: alignment))
            : AnyLayout(HStackLayout())
        layout { content }
    }
}
