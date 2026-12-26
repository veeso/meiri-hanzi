// SPDX-License-Identifier: MPL-2.0

import SwiftUI

struct PrivacyView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Meiri Hanzi uses the date on your iPhone to choose a lesson. Lessons, stroke diagrams and your settings stay on this iPhone. The app has no account, advertising, analytics or tracking, and keeps no record of the characters you view. Speech uses Apple's speech synthesizer.")
            Text("Daily reminders are scheduled on this iPhone and sent by iOS without a server.")
            Link("Privacy policy", destination: URL(string: "https://meiri-hanzi.veeso.dev/privacy.html")!)
            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .navigationTitle("Privacy")
        .navigationBarTitleDisplayMode(.inline)
    }
}
