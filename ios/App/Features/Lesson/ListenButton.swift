// SPDX-License-Identifier: MPL-2.0

import SwiftUI

struct ListenButton: View {
    let pinyin: String
    let play: () -> Void

    var body: some View {
        Button("Listen to \(pinyin)", systemImage: "speaker.wave.2.fill", action: play)
            .labelStyle(.iconOnly)
            .buttonStyle(.bordered)
            .buttonBorderShape(.circle)
            .controlSize(.large)
    }
}
