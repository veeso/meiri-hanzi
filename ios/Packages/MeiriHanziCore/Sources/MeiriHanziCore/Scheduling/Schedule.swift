// SPDX-License-Identifier: MPL-2.0

import Foundation

public struct Schedule {
    /// One ordered list of characters or words that applies from a local start date.
    public struct Version: Codable, Equatable {
        /// A local Gregorian date written `YYYY-MM-DD`.
        let start: String
        let order: [String]

        /// The start of the local day, or `nil` when `start` is not a real date such as `2026-02-30`.
        func startDate(in calendar: Calendar) -> Date? {
            guard start.range(of: #"\A[0-9]{4}-[0-9]{2}-[0-9]{2}\z"#, options: .regularExpression) != nil else { return nil }
            let parts = start.split(separator: "-").compactMap { Int($0) }
            guard let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else { return nil }
            let day = calendar.dateComponents([.year, .month, .day], from: date)
            guard [day.year, day.month, day.day] == parts else { return nil }
            return calendar.startOfDay(for: date)
        }
    }

    public static let defaultCollection = "everyday"
    /// Every collection a learner can choose, in menu order.
    public static let collectionNames: [(id: String, name: String)] = [
        (defaultCollection, "Everyday Chinese"),
        ("hsk1", "HSK 1"),
        ("hsk2", "HSK 2"),
        ("hsk3", "HSK 3"),
        ("hsk4", "HSK 4"),
        ("hsk5", "HSK 5"),
        ("hsk6", "HSK 6"),
        ("hsk7-9", "HSK 7–9"),
    ]

    public static func collectionName(_ id: String) -> String {
        collectionNames.first { $0.id == id }?.name ?? ""
    }

    /// Every lesson and word, independent of the order in which collections show them.
    public let catalog: LessonCatalog
    /// Collection ID to its versions, oldest first.
    public let collections: [String: [Version]]
    /// Collection ID to the dated orders of its words, oldest first.
    public let wordOrders: [String: [Version]]

    public init(lessons: [Lesson], collections: [String: [Version]], words: [WordLesson] = [], wordOrders: [String: [Version]] = [:]) {
        catalog = LessonCatalog(lessons: lessons, words: words)
        self.collections = collections
        self.wordOrders = wordOrders
    }

    /// The shipped collections among `ids`, once each, in menu order; the default when none remain.
    private func shipped(_ ids: [String]) -> [String] {
        let menu = Schedule.collectionNames.map(\.id)
        let known = Set(ids).filter { collections[$0] != nil }.sorted { (menu.firstIndex(of: $0) ?? menu.count, $0) < (menu.firstIndex(of: $1) ?? menu.count, $1) }
        return known.isEmpty ? [Schedule.defaultCollection] : known
    }

    /// The saved comma-separated collection IDs that still ship, in menu order, otherwise the default.
    public func selection(saved: String?) -> [String] {
        shipped((saved ?? "").split(separator: ",").map(String.init))
    }

    /// One entry of a mixed order.
    private struct Entry {
        let spelling: String
        let collection: String
        var isWord = false
    }

    /// Use civil days in the local time zone, including on 23/25-hour days.
    /// Unknown collection IDs are dropped; with none left the default collection applies.
    /// Several collections share one order: each character belongs to the last selected collection that lists it,
    /// the collections interleave in proportion to their sizes, and a pick avoids the previous pick's toneless syllable.
    /// With `includeWords`, the words of the selection interleave the same way, then share the order with the
    /// characters in proportion. Without it the order holds the characters alone.
    public func days(from now: Date, offsets: [Int], collections ids: [String] = [Schedule.defaultCollection],
                     includeWords: Bool, zone: TimeZone = .current) -> [DailyLesson]
    {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let selection = shipped(ids)
        let sources = sources(selection, orders: collections, calendar: calendar) { _ in true }
        let wordSources = includeWords
            ? self.sources(selection, orders: wordOrders, calendar: calendar) { catalog.word(for: $0) != nil }
            : []
        let today = calendar.startOfDay(for: now)
        var mixes: [[[Int]]: (start: Date, entries: [Entry])] = [:]
        return offsets.compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
            let day = calendar.startOfDay(for: date)
            let picks = [sources, wordSources].map { $0.map { $0.versions.lastIndex { $0.start <= day } ?? 0 } }
            if mixes[picks] == nil, !sources.isEmpty {
                let chosen = zip(sources, picks[0]).map { (id: $0.id, version: $0.versions[$1]) }
                let chosenWords = zip(wordSources, picks[1]).map { (id: $0.id, version: $0.versions[$1]) }
                let entries = interleaved([
                    mixedOrder(chosen.map { ($0.id, $0.version.order) }),
                    interleaved(chosenWords.map { source in
                        source.version.order.map { Entry(spelling: $0, collection: source.id, isWord: true) }
                    }),
                ])
                mixes[picks] = (start: (chosen + chosenWords).map(\.version.start).max() ?? day, entries: entries)
            }
            guard let mix = mixes[picks],
                  // Count from noon to noon: a day that skips midnight starts at 01:00.
                  let from = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: mix.start),
                  let to = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day),
                  let elapsed = calendar.dateComponents([.day], from: from, to: to).day
            else { return DailyLesson(date: day, content: .hanzi(.sample), collection: selection[0]) }
            let entry = mix.entries[(elapsed % mix.entries.count + mix.entries.count) % mix.entries.count]
            let content: DailyLesson.Content = if entry.isWord, let word = catalog.word(for: entry.spelling) {
                .word(word)
            } else {
                .hanzi(catalog.lesson(for: entry.spelling) ?? .sample)
            }
            return DailyLesson(date: day, content: content, collection: entry.collection)
        }
    }

    /// The usable dated orders of each selected collection that has one.
    private func sources(_ selection: [String], orders: [String: [Version]], calendar: Calendar,
                         isKnown: (String) -> Bool) -> [(id: String, versions: [(start: Date, order: [String])])]
    {
        selection.compactMap { id in
            let versions = (orders[id] ?? []).compactMap { version -> (start: Date, order: [String])? in
                let order = version.order.filter(isKnown)
                guard !order.isEmpty, let start = version.startDate(in: calendar) else { return nil }
                return (start: start, order: order)
            }
            return versions.isEmpty ? nil : (id: id, versions: versions)
        }
    }

    /// Merge the orders of the selected collections, given in menu order, into one.
    private func mixedOrder(_ orders: [(id: String, order: [String])]) -> [Entry] {
        var claimed = Set<String>()
        var owned: [[Entry]] = []
        for (id, order) in orders.reversed() {
            let kept = order.filter { !claimed.contains($0) }
            claimed.formUnion(kept)
            owned.insert(kept.map { Entry(spelling: $0, collection: id) }, at: 0)
        }
        return interleaved(owned) { next, previous in
            guard let syllable = catalog.lesson(for: previous.spelling)?.syllable else { return false }
            return catalog.lesson(for: next.spelling)?.syllable == syllable
        }
    }

    /// Spread the streams over one order in proportion to their sizes, ties going to the earlier stream.
    /// A head that `clashes` with the previous pick waits while another one does not.
    private func interleaved(_ streams: [[Entry]], clashes: (Entry, Entry) -> Bool = { _, _ in false }) -> [Entry] {
        let streams = streams.filter { !$0.isEmpty }
        guard streams.count > 1 else { return streams.first ?? [] }
        let total = streams.reduce(0) { $0 + $1.count }
        var heads = Array(repeating: 0, count: streams.count)
        var merged: [Entry] = []
        while merged.count < total {
            // Entry j of n sorts at (2j + 1) / 2n; compare the fractions by cross-multiplying.
            let candidates = streams.indices.filter { heads[$0] < streams[$0].count }.sorted { a, b in
                let (left, right) = ((2 * heads[a] + 1) * 2 * streams[b].count, (2 * heads[b] + 1) * 2 * streams[a].count)
                return left == right ? a < b : left < right
            }
            let pick = candidates.first { index in
                merged.last.map { !clashes(streams[index][heads[index]], $0) } ?? true
            } ?? candidates[0]
            merged.append(streams[pick][heads[pick]])
            heads[pick] += 1
        }
        return merged
    }

    public func recent(at now: Date, collections: [String] = [Schedule.defaultCollection], includeWords: Bool, zone: TimeZone = .current) -> [DailyLesson] {
        days(from: now, offsets: (0 ..< 30).map { -$0 }, collections: collections, includeWords: includeWords, zone: zone)
    }

    public func upcoming(at now: Date, collections: [String] = [Schedule.defaultCollection], includeWords: Bool, zone: TimeZone = .current) -> [DailyLesson] {
        days(from: now, offsets: Array(0 ... 7), collections: collections, includeWords: includeWords, zone: zone)
    }
}
