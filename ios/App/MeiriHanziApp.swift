import SwiftUI
import WidgetKit

@main
struct MeiriHanziApp: App {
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
                for key in [Appearance.key, StrokePlayback.speedKey, StrokePlayback.autoPlayKey] {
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

extension Color {
    static let vermilion = Color(red: 222.0 / 255, green: 41.0 / 255, blue: 16.0 / 255)
}

struct HomeView: View {
    @Environment(\.scenePhase) private var phase
    @AppStorage(Schedule.collectionKey, store: Schedule.preferences) private var collection = Schedule.defaultCollection
    @State private var days = Self.schedule.recent(at: Self.lessonTime, collections: Self.schedule.savedSelection)
    @State private var showingHistory = false
    @State private var historyPath: [Date] = []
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
        TabView(selection: $showingHistory) {
            NavigationStack {
                if let today = days.first {
                    LessonView(day: today)
                        // A new collection can show another character on the same date.
                        .id("\(today.date.timeIntervalSince1970)-\(today.lesson.character)")
                        .navigationTitle("Meiri Hanzi")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("Settings", systemImage: "gearshape") { showingSettings = true }
                            }
                        }
                }
            }
            .tabItem { Label("Today", systemImage: "sun.max") }
            .tag(false)
            NavigationStack(path: $historyPath) {
                List(days) { day in
                    NavigationLink(value: day.date) {
                        HStack(spacing: 16) {
                            Text(day.lesson.character).font(.largeTitle)
                            VStack(alignment: .leading) {
                                Text(day.lesson.pinyin).font(.headline)
                                Text(day.lesson.gloss).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(day.date, format: .dateTime.month().day())
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .navigationTitle("Last 30 days")
                .navigationDestination(for: Date.self) { date in
                    if let day = days.first(where: { $0.date == date }) {
                        LessonView(day: day)
                            .id("\(day.date.timeIntervalSince1970)-\(day.lesson.character)")
                            .navigationBarTitleDisplayMode(.inline)
                    }
                }
            }
            .tabItem { Label("History", systemImage: "calendar") }
            .tag(true)
        }
        .onAppear { applyAppearance() }
        .onChange(of: appearance) { applyAppearance() }
        .sheet(isPresented: $showingSettings) { SettingsView(collection: $collection) }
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
            showingSettings = false
            historyPath = []
            showingHistory = false
            refresh()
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
        if let selected = historyPath.last, !days.contains(where: { $0.date == selected }) {
            historyPath = []
        }
    }
}
