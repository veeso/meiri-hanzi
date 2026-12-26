// SPDX-License-Identifier: MPL-2.0

import MeiriHanziCore
import SwiftUI
import UserNotifications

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
