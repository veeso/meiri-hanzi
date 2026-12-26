// SPDX-License-Identifier: MPL-2.0

import MeiriHanziCore
import SwiftUI

enum History {
    struct Month: Identifiable {
        let start: Date
        let days: [DailyLesson]
        var id: Date { start }
    }

    /// Group days by their month in `calendar`, keeping the input order.
    static func months(_ days: [DailyLesson], calendar: Calendar) -> [Month] {
        var months: [Month] = []
        var current: DateComponents?
        for day in days {
            let parts = calendar.dateComponents([.year, .month], from: day.date)
            if parts == current, let last = months.popLast() {
                months.append(Month(start: last.start, days: last.days + [day]))
            } else {
                let start = calendar.dateInterval(of: .month, for: day.date)?.start ?? day.date
                months.append(Month(start: start, days: [day]))
                current = parts
            }
        }
        return months
    }

    /// The date next to `date` in `days`, which is newest first, or nil past either end.
    static func adjacent(to date: Date, newer: Bool, in days: [DailyLesson]) -> Date? {
        guard let index = days.firstIndex(where: { $0.date == date }) else { return nil }
        let target = newer ? index - 1 : index + 1
        return days.indices.contains(target) ? days[target].date : nil
    }
}

extension EnvironmentValues {
    /// False for lessons the pager keeps beside the visible one.
    @Entry var isActivePage = true
}

/// The last 30 days as month grids of calendar pages that hide the reading.
struct HistoryGrid: View {
    let days: [DailyLesson]
    let open: (Date) -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 8), count: dynamicTypeSize.isAccessibilitySize ? 3 : 5)
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                ForEach(History.months(days, calendar: .current)) { month in
                    VStack(alignment: .leading, spacing: 12) {
                        Text(month.start, format: .dateTime.month(.wide).year())
                            .font(.title3.weight(.semibold))
                            .accessibilityAddTraits(.isHeader)
                        LazyVGrid(columns: columns, spacing: 8) {
                            ForEach(month.days) { day in
                                cell(day)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
            .padding()
        }
        .background(Color(uiColor: .systemGroupedBackground))
    }

    private func cell(_ day: DailyLesson) -> some View {
        let isToday = day.date == days.first?.date
        let date = day.date.formatted(.dateTime.weekday(.wide).month(.wide).day())
        return Button { open(day.date) } label: {
            VStack(spacing: 0) {
                Text(isToday ? "Today" : day.date.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .foregroundStyle(isToday ? Color.white : Color.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 3)
                    .background(isToday ? Color.vermilion : Color(uiColor: .tertiarySystemFill))
                VStack(spacing: 2) {
                    // A word of four characters shrinks to fit the cell.
                    Text(day.spelling)
                        .font(.title)
                        .lineLimit(1)
                        .minimumScaleFactor(0.4)
                        .padding(.horizontal, 2)
                    Text(day.date, format: .dateTime.day())
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 8)
            }
            .frame(maxWidth: .infinity)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay {
                if isToday { RoundedRectangle(cornerRadius: 10).strokeBorder(Color.vermilion, lineWidth: 2) }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(isToday ? "Today, " : "")\(date), \(day.spelling)")
        .accessibilityIdentifier("historyDay")
    }
}

/// Lessons of the 30-day window in a horizontal pager, newest on the left as in the grid.
struct HistoryPager: View {
    let days: [DailyLesson]
    @Binding var selection: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visits = 0

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(days) { day in
                        let isActive = day.date == selection
                        DailyLessonView(day: day)
                            // Each change rebuilds the old and new pages, which stops speech and restarts writing.
                            // The count keeps a page from reviving the state of its earlier visit.
                            .id("\(day.date.timeIntervalSince1970)-\(day.spelling)-\(isActive ? "active\(visits)" : "inactive")")
                            .accessibilityHidden(!isActive)
                            .environment(\.isActivePage, isActive)
                            .containerRelativeFrame(.horizontal)
                            .id(day.date)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $selection)
            // scrollPosition alone opens the second page as the first one.
            .onAppear { if let selection { proxy.scrollTo(selection) } }
            .onChange(of: selection) { visits += 1 }
            .scrollIndicators(.hidden)
            // Page across the full width so a landscape safe area does not show the next lesson.
            .ignoresSafeArea(.container, edges: .horizontal)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // The pages are lazy, so the bar follows the selection instead of any one page.
                if let day = days.first(where: { $0.date == selection }) {
                    ToolbarItem(placement: .topBarTrailing) { BookmarkButton(spelling: day.spelling) }
                    if #available(iOS 26, *) {
                        ToolbarSpacer(.fixed, placement: .topBarTrailing)
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    step("Next day", systemImage: "chevron.left", newer: true)
                    step("Previous day", systemImage: "chevron.right", newer: false)
                }
            }
        }
    }

    private func step(_ title: LocalizedStringKey, systemImage: String, newer: Bool) -> some View {
        let target = selection.flatMap { History.adjacent(to: $0, newer: newer, in: days) }
        return Button(title, systemImage: systemImage) {
            withAnimation(reduceMotion ? nil : .default) { selection = target }
        }
        .disabled(target == nil)
    }
}
