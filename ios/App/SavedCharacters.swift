// SPDX-License-Identifier: MPL-2.0

import Foundation

/// The characters a learner kept, newest first. Only the characters are stored; lessons come from the catalog.
enum SavedCharacters {
    static let key = "savedCharacters"

    /// The saved comma-separated characters that have a lesson, once each, in stored order.
    static func selection(saved: String?, schedule: Schedule) -> [String] {
        var seen = Set<String>()
        return (saved ?? "").split(separator: ",").map(String.init).filter {
            schedule.lesson(for: $0) != nil && seen.insert($0).inserted
        }
    }

    /// Remove a saved character, or put a new one first.
    static func toggle(_ character: String, in ids: inout [String]) {
        if let index = ids.firstIndex(of: character) {
            ids.remove(at: index)
        } else {
            ids.insert(character, at: 0)
        }
    }
}
