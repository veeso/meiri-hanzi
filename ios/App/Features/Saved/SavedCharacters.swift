// SPDX-License-Identifier: MPL-2.0

import Foundation
import MeiriHanziCore

/// The characters and words a learner kept, newest first. Only their spellings are stored; lessons come from the
/// catalogs. A word has two characters or more, so both kinds share one list.
enum SavedCharacters {
    static let key = "savedCharacters"

    /// The saved comma-separated spellings that have a lesson, once each, in stored order.
    static func selection(saved: String?, schedule: Schedule) -> [String] {
        var seen = Set<String>()
        return (saved ?? "").split(separator: ",").map(String.init).filter {
            (schedule.catalog.lesson(for: $0) != nil || schedule.catalog.word(for: $0) != nil) && seen.insert($0).inserted
        }
    }

    /// Remove a saved character or word, or put a new one first.
    static func toggle(_ spelling: String, in ids: inout [String]) {
        if let index = ids.firstIndex(of: spelling) {
            ids.remove(at: index)
        } else {
            ids.insert(spelling, at: 0)
        }
    }
}
