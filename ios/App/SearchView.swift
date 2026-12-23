import SwiftUI

/// Looks up one Hanzi in the whole catalog and opens its lesson without a date or collection.
struct SearchView: View {
    let schedule: Schedule
    @Binding var query: String
    @Binding var path: [String]
    @State private var isComposing = false
    @State private var isEditing = false

    var body: some View {
        VStack(spacing: 12) {
            field
                .frame(maxWidth: 600)
                .padding(.horizontal, 16)
                .padding(.top, 10)
            // Marked text is not a query yet, so show neither a stale result nor an error.
            if isComposing {
                Spacer()
            } else {
                result
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle("Search")
        .navigationBarTitleDisplayMode(.large)
        .navigationDestination(for: String.self) { character in
            if let lesson = schedule.lesson(for: character) {
                LessonView(lesson: lesson)
                    .navigationTitle("Search")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) { BookmarkButton(character: character) }
                    }
            }
        }
        .onChange(of: path) {
            if !path.isEmpty { endEditing() }
        }
        // Clear and the widget route empty the query, which also drops any composition.
        .onChange(of: query) {
            if query.isEmpty { isComposing = false }
        }
    }

    private var field: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            HanziField(text: $query, isComposing: $isComposing, isEditing: $isEditing, onSubmit: submit)
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear")
                .accessibilityIdentifier("clearHanzi")
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, query.isEmpty ? 10 : 0)
        .background(Color(uiColor: .systemGray5), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay {
            if isEditing {
                RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(Color.vermilion, lineWidth: 2)
            }
        }
    }

    @ViewBuilder private var result: some View {
        switch HanziSearch(query, schedule: schedule) {
        case .empty:
            CenteredMessage(systemImage: "magnifyingglass", title: "Find a character",
                            detail: "Type or paste one simplified Hanzi to search all collections.")
        case let .unknown(character):
            CenteredMessage(systemImage: "magnifyingglass", title: "No lesson for “\(character)”",
                            detail: "Try another simplified Hanzi.")
        case .invalid:
            CenteredMessage(systemImage: "magnifyingglass", title: "Enter one Hanzi",
                            detail: "Use a single simplified character, like 学.")
        case let .match(lesson):
            ScrollView {
                NavigationLink(value: lesson.character) { LessonRow(lesson: lesson) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(lesson.character), \(lesson.pinyin), \(lesson.gloss)")
                    .accessibilityIdentifier("searchLesson")
                    .background(Color(uiColor: .secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .frame(maxWidth: 600)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 16)
            }
        }
    }

    private func submit() {
        endEditing()
        if case let .match(lesson) = HanziSearch(query, schedule: schedule) {
            path = [lesson.character]
        }
    }

    private func endEditing() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}
