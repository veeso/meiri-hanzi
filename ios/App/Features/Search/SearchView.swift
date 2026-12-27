// SPDX-License-Identifier: MPL-2.0

import MeiriHanziCore
import SwiftUI

/// Looks up Hanzi or pinyin in the whole catalog and opens a lesson without a date or collection.
struct SearchView: View {
    let schedule: Schedule
    @Binding var query: String
    @Binding var path: [String]
    @State private var isComposing = false
    @State private var isEditing = false
    /// Prepared when Search first appears, so that launch never pays for it.
    @State private var index: HanziSearch.Index?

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
        .onAppear {
            if index == nil { index = HanziSearch.Index(catalog: schedule.catalog) }
        }
        .navigationTitle("Search")
        .navigationBarTitleDisplayMode(.large)
        .navigationDestination(for: String.self) { spelling in
            destination(spelling)
                .navigationTitle("Search")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) { BookmarkButton(spelling: spelling) }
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

    @ViewBuilder private func destination(_ spelling: String) -> some View {
        if let lesson = schedule.catalog.lesson(for: spelling) {
            LessonView(lesson: lesson)
        } else if let word = schedule.catalog.word(for: spelling) {
            WordLessonView(word: word)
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
        if let search = index?.search(query) {
            switch search {
            case .empty:
                CenteredMessage(systemImage: "magnifyingglass", title: "Find a character or word",
                                detail: "Enter simplified Hanzi or pinyin, with or without tones.")
            case let .unknown(character):
                CenteredMessage(systemImage: "magnifyingglass", title: "No lesson for “\(character)”",
                                detail: "Try another simplified Hanzi.")
            case let .noResults(text):
                CenteredMessage(systemImage: "magnifyingglass", title: "No results for “\(text)”",
                                detail: "Try another character, word or pinyin spelling.")
            case .invalid:
                CenteredMessage(systemImage: "magnifyingglass", title: "Enter Hanzi or pinyin",
                                detail: "Try 学, 学生 or xuesheng.")
            case let .hanzi(hits), let .pinyin(hits):
                list(hits)
            }
        } else {
            Spacer()
        }
    }

    private func list(_ hits: [HanziSearch.Hit]) -> some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(hits, id: \.character) { hit in
                    NavigationLink(value: hit.character) { LessonRow(character: hit.character, readings: hit.readings) }
                        .buttonStyle(.plain)
                        .accessibilityLabel(label(hit))
                        .accessibilityIdentifier("searchLesson")
                    if hit.character != hits.last?.character {
                        Divider()
                    }
                }
            }
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
        // New results start at the top instead of keeping the previous list's scroll position.
        .id(query)
    }

    /// The character or word, then each reading and its meanings, read as one element.
    private func label(_ hit: HanziSearch.Hit) -> String {
        ([hit.character] + hit.readings.flatMap { [$0.pinyin, $0.meanings.joined(separator: "; ")] })
            .joined(separator: ", ")
    }

    private func submit() {
        endEditing()
        // Only the exact spelling opens a lesson. A suggestion never stands in for it.
        if case let .hanzi(hits)? = index?.search(query), let hit = hits.first,
           hit.character == query.trimmingCharacters(in: .whitespacesAndNewlines)
        {
            path = [hit.character]
        }
    }

    private func endEditing() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}
