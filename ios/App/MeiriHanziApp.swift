// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import WidgetKit

@main
struct MeiriHanziApp: App {
    @UIApplicationDelegateAdaptor(ReminderDelegate.self) private var delegate

    #if DEBUG
        init() {
            // Set up the app's persistent domain in a separate launch from playback.
            let defaults = UserDefaults.standard
            switch ProcessInfo.processInfo.environment["UITEST_STROKE_PREFERENCES"] {
            case "seed":
                defaults.set(StrokeSpeed.slow.rawValue, forKey: StrokePlayback.speedKey)
                defaults.set(true, forKey: StrokePlayback.autoPlayKey)
            case "clear":
                defaults.removeObject(forKey: StrokePlayback.speedKey)
                defaults.removeObject(forKey: StrokePlayback.autoPlayKey)
            default:
                break
            }
            if ProcessInfo.processInfo.environment["UITEST_SETTINGS"] == "clear" {
                Schedule.preferences.removeObject(forKey: Schedule.collectionKey)
                let keys = [Appearance.key, StrokePlayback.speedKey, StrokePlayback.autoPlayKey, Reminders.key, SavedCharacters.key]
                for key in keys {
                    defaults.removeObject(forKey: key)
                }
            }
        }
    #endif

    var body: some Scene {
        WindowGroup {
            HomeView()
                .tint(.vermilion)
        }
    }
}

struct HomeView: View {
    @Environment(\.scenePhase) private var phase
    @AppStorage(Schedule.collectionKey, store: Schedule.preferences) private var collection = Schedule.defaultCollection
    @State private var days = Self.schedule.recent(at: Self.lessonTime, collections: Self.schedule.savedSelection)
    private enum AppTab: Hashable {
        case today, saved, history, search
    }

    @State private var tab = AppTab.today
    @State private var savedPath: [String] = []
    @State private var historyPath: [Date] = []
    @State private var historyDate: Date?
    @State private var searchPath: [String] = []
    @State private var searchQuery = ""
    @AppStorage(Appearance.key) private var appearance = Appearance.system
    @State private var showingSettings = false

    private static var lessonTime: Date {
        #if DEBUG
            // Let UI tests exercise a known date through both real lesson routes.
            if let value = ProcessInfo.processInfo.environment["UITEST_LESSON_TIME"], let seconds = Double(value) {
                return Date(timeIntervalSince1970: seconds)
            }
        #endif
        return .now
    }

    /// UI tests would meet the system prompt in every launch, so only a test that sets
    /// `UITEST_FIRST_RUN_REMINDER` sees it.
    private static var asksAboutReminders: Bool {
        #if DEBUG
            let environment = ProcessInfo.processInfo.environment
            return environment["UITEST_FIRST_RUN_REMINDER"] == "1" || !environment.keys.contains { $0.hasPrefix("UITEST_") }
        #else
            return true
        #endif
    }

    private static let schedule: Schedule = {
        #if DEBUG
            // Let UI tests show lessons with words and sentences before the catalog has any.
            if let value = ProcessInfo.processInfo.environment["UITEST_LESSONS"],
               let lessons = try? JSONDecoder().decode([Lesson].self, from: Data(value.utf8))
            {
                return Schedule(lessons: lessons + Schedule.shared.lessons, collections: Schedule.shared.collections)
            }
        #endif
        return .shared
    }()

    #if DEBUG
        private static var testColorScheme: ColorScheme? {
            switch ProcessInfo.processInfo.environment["UITEST_APPEARANCE"] {
            case "light": .light
            case "dark": .dark
            default: nil
            }
        }
    #endif

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack {
                if let today = days.first {
                    LessonView(day: today)
                        // A new collection can show another character on the same date.
                        .id("\(today.date.timeIntervalSince1970)-\(today.lesson.character)")
                        .navigationTitle("Meiri Hanzi")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                BookmarkButton(character: today.lesson.character)
                            }
                            if #available(iOS 26, *) {
                                ToolbarSpacer(.fixed, placement: .topBarTrailing)
                            }
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("Settings", systemImage: "gearshape") { showingSettings = true }
                            }
                        }
                }
            }
            .tabItem { Label("Today", systemImage: "sun.max") }
            .tag(AppTab.today)
            NavigationStack(path: $savedPath) {
                SavedView(schedule: Self.schedule)
            }
            .tabItem { Label("Saved", systemImage: "bookmark") }
            .tag(AppTab.saved)
            NavigationStack(path: $historyPath) {
                HistoryGrid(days: days) { date in
                    historyDate = date
                    historyPath = [date]
                }
                .navigationTitle("Last 30 days")
                .navigationDestination(for: Date.self) { _ in
                    HistoryPager(days: days, selection: $historyDate)
                }
            }
            .tabItem { Label("History", systemImage: "calendar") }
            .tag(AppTab.history)
            NavigationStack(path: $searchPath) {
                SearchView(schedule: Self.schedule, query: $searchQuery, path: $searchPath)
            }
            .tabItem { Label("Search", systemImage: "magnifyingglass") }
            .tag(AppTab.search)
        }
        .environment(\.lessonSchedule, Self.schedule)
        .onAppear {
            applyAppearance()
            // A cold launch may not deliver a scene phase change.
            rescheduleReminders(askFirst: Self.asksAboutReminders)
        }
        .onChange(of: appearance) { applyAppearance() }
        .sheet(isPresented: $showingSettings) { SettingsView(collection: $collection) }
        .onChange(of: historyPath) {
            if historyPath.isEmpty { historyDate = nil }
        }
        .onChange(of: collection) {
            refresh()
            WidgetCenter.shared.reloadAllTimelines()
        }
        .onChange(of: phase) { _, value in
            if value == .active { refresh() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            refresh()
            WidgetCenter.shared.reloadAllTimelines()
        }
        .onOpenURL { url in
            guard url == DailyLesson.homeURL else { return }
            showToday()
        }
        .onReceive(NotificationCenter.default.publisher(for: Reminders.tapped)) { _ in
            showToday()
        }
    }

    private func showToday() {
        showingSettings = false
        historyPath = []
        historyDate = nil
        savedPath = []
        searchPath = []
        searchQuery = ""
        tab = .today
        refresh()
    }

    /// Replacing the pending reminders cancels today's, so any activation counts as a visit.
    private func rescheduleReminders(askFirst: Bool = false) {
        let selection = Self.schedule.selection(saved: collection)
        Task {
            if askFirst { await Reminders.askOnFirstLaunch() }
            await Reminders.reschedule(at: Self.lessonTime, collections: selection, schedule: Self.schedule)
        }
    }

    private func applyAppearance() {
        #if DEBUG
            Appearance.apply(Self.testColorScheme ?? appearance.colorScheme)
        #else
            Appearance.apply(appearance.colorScheme)
        #endif
    }

    private func refresh() {
        days = Self.schedule.recent(at: Self.lessonTime, collections: Self.schedule.selection(saved: collection))
        if let selected = historyDate, !days.contains(where: { $0.date == selected }) {
            historyPath = []
            historyDate = nil
        }
        rescheduleReminders()
    }
}
