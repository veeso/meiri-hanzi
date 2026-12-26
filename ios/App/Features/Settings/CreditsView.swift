// SPDX-License-Identifier: MPL-2.0

import SwiftUI

struct CreditsView: View {
    private let repository = URL(string: "https://github.com/veeso/meiri-hanzi")!

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Meiri Hanzi is open source under the Mozilla Public License 2.0. Lesson data and artwork have separate terms.")
                Link("Mozilla Public License 2.0", destination: URL(string: "https://www.mozilla.org/MPL/2.0/")!)
                if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String {
                    Link("Source code for version \(version)", destination: repository.appending(path: "tree/v\(version)"))
                    Link("Third-party notices", destination: repository.appending(path: "blob/v\(version)/NOTICE.md"))
                }
                Text("Readings and meanings draw on Unihan. HSK levels come from chinesetest.cn via ofou/hsk. The mirror’s MIT license does not cover the official syllabus.")
                notice("Unicode License v3", resource: "LICENSE-Unicode")
                notice("ofou/hsk MIT license", resource: "LICENSE-ofou-hsk")
                Divider()
                Link("Make Me a Hanzi", destination: URL(string: "https://github.com/skishore/makemeahanzi")!)
                Text(StrokeBook.shared?.notice ?? "Stroke data unavailable.")
                Text("The App Store license terms do not apply to the stroke data. You may copy, modify and redistribute it under the Arphic Public License.")
                if let url = Bundle.main.url(forResource: "ARPHICPL", withExtension: "TXT"),
                   let license = try? String(contentsOf: url, encoding: .utf8)
                {
                    if let data = Bundle.main.url(forResource: "strokes", withExtension: "json") {
                        ShareLink(items: [data, url]) { Label("Share data and license", systemImage: "square.and.arrow.up") }
                    }
                    Text(license).font(.footnote).textSelection(.enabled)
                }
                Divider()
                Link("CC-CEDICT", destination: URL(string: "https://cc-cedict.org/wiki/")!)
                Text("We adapted common words from CC-CEDICT, maintained by MDBG and its contributors. These words and original lesson text by Meiri Hanzi contributors are shared under CC BY-SA 4.0. App Store terms do not restrict this text.")
                if let url = Bundle.main.url(forResource: "CC-BY-SA-4.0", withExtension: "txt"),
                   let license = try? String(contentsOf: url, encoding: .utf8)
                {
                    if let data = Bundle.main.url(forResource: "lessons", withExtension: "json") {
                        ShareLink(items: [data, url]) { Label("Share lessons and license", systemImage: "square.and.arrow.up") }
                    }
                    Text("Word lessons are a separate catalog. Its words, meanings and example sentences are shared under CC BY-SA 4.0. Its HSK levels follow the November 2025 vocabulary list, from the same source as above.")
                    if let data = Bundle.main.url(forResource: "catalog", withExtension: "json") {
                        ShareLink(items: [data, url]) { Label("Share word lessons and license", systemImage: "square.and.arrow.up") }
                    }
                    Text(license).font(.footnote).textSelection(.enabled)
                }
            }
            .padding()
        }
        .navigationTitle("Credits and licenses")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func notice(_ title: String, resource: String) -> some View {
        if let url = Bundle.main.url(forResource: resource, withExtension: "txt"),
           let text = try? String(contentsOf: url, encoding: .utf8)
        {
            DisclosureGroup(title) {
                Text(text).font(.footnote).textSelection(.enabled)
            }
        }
    }
}
