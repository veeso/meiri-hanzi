// SPDX-License-Identifier: MPL-2.0

import MeiriHanziCore
import SwiftUI
import WidgetKit

struct DailyWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DailyLesson

    var body: some View {
        if family == .systemSmall {
            PaperView(entry: entry)
        } else {
            LockScreenView(entry: entry)
        }
    }
}
