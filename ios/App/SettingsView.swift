import SwiftUI

enum Appearance: String, CaseIterable {
    case system, light, dark

    static let key = "appearance"

    var title: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    /// Set on the windows because `preferredColorScheme(nil)` does not return an open sheet to the system scheme.
    static func apply(_ scheme: ColorScheme?) {
        let style: UIUserInterfaceStyle = switch scheme {
        case .light: .light
        case .dark: .dark
        default: .unspecified
        }
        for scene in UIApplication.shared.connectedScenes {
            for window in (scene as? UIWindowScene)?.windows ?? [] {
                window.overrideUserInterfaceStyle = style
            }
        }
    }
}

struct SettingsView: View {
    @Binding var collection: String
    @AppStorage(StrokePlayback.speedKey) private var speed = StrokeSpeed.normal
    @AppStorage(StrokePlayback.autoPlayKey) private var autoPlay = false
    @AppStorage(Appearance.key) private var appearance = Appearance.system
    @Environment(\.dismiss) private var dismiss

    private var selection: [String] { Schedule.shared.selection(saved: collection) }

    /// At least one collection stays selected.
    private func toggle(_ id: String) {
        var ids = selection
        if let index = ids.firstIndex(of: id) {
            guard ids.count > 1 else { return }
            ids.remove(at: index)
        } else {
            ids.append(id)
        }
        collection = ids.joined(separator: ",")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(Schedule.collectionNames, id: \.id) { choice in
                        let isSelected = selection.contains(choice.id)
                        Button {
                            toggle(choice.id)
                        } label: {
                            HStack {
                                Text(choice.name)
                                Spacer()
                                if isSelected {
                                    Image(systemName: "checkmark").accessibilityHidden(true)
                                }
                            }
                        }
                        .foregroundStyle(.primary)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                } header: {
                    Text("Collection")
                } footer: {
                    Text("Lessons mix characters from every selected collection.")
                }
                Section("Playback") {
                    Picker("Stroke speed", selection: $speed) {
                        ForEach(StrokeSpeed.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Toggle("Play strokes automatically", isOn: $autoPlay)
                }
                Section("Appearance") {
                    Picker("Appearance", selection: $appearance) {
                        ForEach(Appearance.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                Section {
                    NavigationLink("About") { AboutView() }
                    NavigationLink("Credits and licenses") { CreditsView() }
                    NavigationLink("Privacy") { PrivacyView() }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Button("Done") { dismiss() }
            }
        }
    }
}

struct CreditsView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Meiri Hanzi source code is licensed under the Elastic License 2.0. Bundled content keeps its own terms.")
                Link("Elastic License 2.0", destination: URL(string: "https://github.com/veeso-dev/meiri-hanzi/blob/main/LICENSE")!)
                Link("Third-party notices", destination: URL(string: "https://github.com/veeso-dev/meiri-hanzi/blob/main/NOTICE.md")!)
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
                Text("Common words are adapted from CC-CEDICT, maintained by MDBG and its contributors, and shared under the Creative Commons Attribution-ShareAlike 4.0 license. The App Store license terms do not apply to them. Example sentences are written for Meiri Hanzi.")
                if let url = Bundle.main.url(forResource: "CC-BY-SA-4.0", withExtension: "txt"),
                   let license = try? String(contentsOf: url, encoding: .utf8)
                {
                    if let data = Bundle.main.url(forResource: "lessons", withExtension: "json") {
                        ShareLink(items: [data, url]) { Label("Share words and license", systemImage: "square.and.arrow.up") }
                    }
                    Text(license).font(.footnote).textSelection(.enabled)
                }
            }
            .padding()
        }
        .navigationTitle("Credits and licenses")
        .navigationBarTitleDisplayMode(.inline)
    }
}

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
            Link("Source code", destination: URL(string: "https://github.com/veeso-dev/meiri-hanzi")!)
            Spacer()
            Text("© 2026 veeso.dev di Christian Visintin").font(.footnote).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct PrivacyView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Meiri Hanzi uses the date on your iPhone to choose a lesson. Lessons, stroke diagrams and your settings stay on this iPhone. The app has no account, advertising, analytics or tracking, and keeps no record of the characters you view. Speech uses Apple's speech synthesizer.")
            Link("Privacy policy", destination: URL(string: "https://meiri-hanzi.veeso.dev/privacy.html")!)
            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .navigationTitle("Privacy")
        .navigationBarTitleDisplayMode(.inline)
    }
}
