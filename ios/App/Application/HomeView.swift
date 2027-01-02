// SPDX-License-Identifier: MPL-2.0

import MeiriHanziCore
import StoreKit
import SwiftUI
import WidgetKit

struct HomeView: View {
    @Environment(\.scenePhase) private var phase
    @Environment(\.requestReview) private var requestReview
    @AppStorage(ReviewPrompt.key) private var reviewState: Data?
    /// The review waits for this, so the two system prompts never compete.
    @State private var askedAboutReminders = false
    @AppStorage(Schedule.collectionKey, store: Schedule.preferences) private var collection = Schedule.defaultCollection
    @State private var includeWords = Schedule.savedIncludeWords
    @State private var days = Self.schedule.recent(at: Self.lessonTime, collections: Self.schedule.savedSelection,
                                                   includeWords: Self.scheduled(Schedule.savedIncludeWords))
    /// Counts widget and reminder opens, which rebuild the stacks to drop pushed word lessons.
    @State private var opens = 0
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

    /// Whether the schedule mixes in words. UI tests of fixed characters leave them out.
    private static func scheduled(_ includeWords: Bool) -> Bool {
        #if DEBUG
            if ProcessInfo.processInfo.environment["UITEST_HANZI_ONLY"] == "1" { return false }
        #endif
        return includeWords
    }

    private static let schedule: Schedule = {
        #if DEBUG
            // Let UI tests show lessons with words and sentences before the catalog has any.
            if let value = ProcessInfo.processInfo.environment["UITEST_LESSONS"],
               let lessons = try? JSONDecoder().decode([Lesson].self, from: Data(value.utf8))
            {
                let shared = Schedule.shared
                return Schedule(lessons: lessons + shared.catalog.lessons, collections: shared.collections,
                                words: shared.catalog.words, wordOrders: shared.wordOrders)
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
                    DailyLessonView(day: today)
                        // A new collection can show another lesson on the same date.
                        .id("\(today.date.timeIntervalSince1970)-\(today.spelling)")
                        // On the lesson itself, so leaving Today cancels it.
                        .task(id: phase == .active && askedAboutReminders) {
                            guard phase == .active, askedAboutReminders else { return }
                            await countLaunchForReview()
                        }
                        .navigationTitle("Meiri Hanzi")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                BookmarkButton(spelling: today.spelling)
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
            .id(opens)
            .tabItem { Label("Today", systemImage: "sun.max") }
            .tag(AppTab.today)
            NavigationStack(path: $savedPath) {
                SavedView(schedule: Self.schedule)
            }
            .id(opens)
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
            .id(opens)
            .tabItem { Label("History", systemImage: "calendar") }
            .tag(AppTab.history)
            NavigationStack(path: $searchPath) {
                SearchView(schedule: Self.schedule, query: $searchQuery, path: $searchPath)
            }
            .id(opens)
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
        .sheet(isPresented: $showingSettings) { SettingsView(collection: $collection, includeWords: $includeWords) }
        .onChange(of: historyPath) {
            if historyPath.isEmpty { historyDate = nil }
        }
        .onChange(of: collection) {
            refresh()
            WidgetCenter.shared.reloadAllTimelines()
        }
        .onChange(of: includeWords) {
            // The widgets read the saved value, so save it before reloading them.
            Schedule.preferences.set(includeWords, forKey: Schedule.includeWordsInDailyLessonsKey)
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
        opens += 1
        tab = .today
        refresh()
    }

    /// Replacing the pending reminders cancels today's, so any activation counts as a visit.
    private func rescheduleReminders(askFirst: Bool = false) {
        Task {
            if askFirst {
                await Reminders.askOnFirstLaunch()
                askedAboutReminders = true
            }
            // Read the choices after the permission prompt, which can stay up while they change.
            await Reminders.reschedule(at: Self.lessonTime, collections: Self.schedule.selection(saved: collection),
                                       includeWords: Self.scheduled(includeWords), schedule: Self.schedule)
        }
    }

    /// Counts this launch toward the store review, and asks when it is due.
    private func countLaunchForReview() async {
        #if DEBUG
            // UI tests would meet the store prompt once their launches add up.
            if ProcessInfo.processInfo.environment.keys.contains(where: { $0.hasPrefix("UITEST_") }) { return }
        #endif
        // Let Today draw first.
        await Task.yield()
        guard !Task.isCancelled, tab == .today, !showingSettings, ReviewPrompt.claimLaunch(),
              let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        else { return }
        let (state, request) = ReviewState.saved(reviewState)
            .launch(day: ReviewState.dayIndex(.now, zone: .current), version: version)
        guard let saved = try? JSONEncoder().encode(state) else { return }
        reviewState = saved
        if request { requestReview() }
    }

    private func applyAppearance() {
        #if DEBUG
            Appearance.apply(Self.testColorScheme ?? appearance.colorScheme)
        #else
            Appearance.apply(appearance.colorScheme)
        #endif
    }

    private func refresh() {
        days = Self.schedule.recent(at: Self.lessonTime, collections: Self.schedule.selection(saved: collection),
                                    includeWords: Self.scheduled(includeWords))
        if let selected = historyDate, !days.contains(where: { $0.date == selected }) {
            historyPath = []
            historyDate = nil
        }
        rescheduleReminders()
    }
}
