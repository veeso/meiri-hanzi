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
    @State private var days = Self.schedule.recent(at: Self.lessonTime)
    @State private var showingHistory = false
    @State private var historyPath: [Date] = []
    @State private var showingCredits = false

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
                        .id(today.date)
                        .navigationTitle("Meiri Hanzi")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            Button("Licenses", systemImage: "info.circle") { showingCredits = true }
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
                            .navigationBarTitleDisplayMode(.inline)
                    }
                }
            }
            .tabItem { Label("History", systemImage: "calendar") }
            .tag(true)
        }
        #if DEBUG
        .preferredColorScheme(Self.testColorScheme)
        #endif
        .sheet(isPresented: $showingCredits) { CreditsView() }
        .onChange(of: phase) { _, value in
            if value == .active { refresh() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            refresh()
            WidgetCenter.shared.reloadAllTimelines()
        }
        .onOpenURL { url in
            guard url == DailyLesson.homeURL else { return }
            showingCredits = false
            historyPath = []
            showingHistory = false
            refresh()
        }
    }

    private func refresh() {
        days = Self.schedule.recent(at: Self.lessonTime)
        if let selected = historyPath.last, !days.contains(where: { $0.date == selected }) {
            historyPath = []
        }
    }
}

struct CreditsView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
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
            .navigationTitle("Licenses")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}
