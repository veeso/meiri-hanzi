// SPDX-License-Identifier: MPL-2.0

import SwiftUI

struct AboutView: View {
    private var version: String {
        let info = Bundle.main.infoDictionary
        return "Version \(info?["CFBundleShortVersionString"] as? String ?? "") (\(info?["CFBundleVersion"] as? String ?? ""))"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Meiri Hanzi 每日汉字").font(.title2.bold())
            Text(version).foregroundStyle(.secondary)
            Text("One simplified Chinese character each day.")
            Link("Website", destination: URL(string: "https://meiri-hanzi.veeso.dev/")!)
            Link("Source code", destination: URL(string: "https://github.com/veeso/meiri-hanzi")!)
            Spacer()
            Text("© 2026 veeso.dev di Christian Visintin").font(.footnote).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }
}
