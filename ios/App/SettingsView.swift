// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import UserNotifications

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
    @Binding var includeWords: Bool
    @AppStorage(StrokePlayback.speedKey) private var speed = StrokeSpeed.normal
    @AppStorage(StrokePlayback.autoPlayKey) private var autoPlay = false
    @AppStorage(Appearance.key) private var appearance = Appearance.system
    @AppStorage(Reminders.key) private var reminder = false
    @State private var notificationsDenied = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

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

    /// Turning on asks iOS for permission first and stays off when it is refused.
    private var reminderBinding: Binding<Bool> {
        Binding(
            get: { reminder },
            set: { enabled in
                if !enabled {
                    reminder = false
                    notificationsDenied = false
                }
                Task { @MainActor in
                    if enabled {
                        let granted = await Reminders.requestAuthorization()
                        reminder = granted
                        notificationsDenied = !granted
                    }
                    await Reminders.reschedule(at: .now, collections: selection, includeWords: includeWords, schedule: .shared)
                }
            }
        )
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
                    Toggle("Include words in daily lessons", isOn: $includeWords)
                } header: {
                    Text("Collection")
                } footer: {
                    Text(includeWords
                        ? "Lessons mix characters and words from every selected collection."
                        : "Lessons mix characters from every selected collection.")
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
                    Toggle("Daily reminder", isOn: reminderBinding)
                    if notificationsDenied {
                        Button("Open iOS Settings") {
                            if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                        }
                    }
                } header: {
                    Text("Reminder")
                } footer: {
                    if notificationsDenied {
                        Text("Notifications for Meiri Hanzi are off in iOS Settings.")
                    } else {
                        Text("At 6 PM with the day’s lesson, only on days you haven’t opened Meiri Hanzi.")
                    }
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
            .task {
                // Notifications may have been turned off in iOS Settings since the reminder was enabled.
                let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
                notificationsDenied = reminder && status == .denied
            }
        }
    }
}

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
