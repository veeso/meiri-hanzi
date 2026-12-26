// SPDX-License-Identifier: MPL-2.0

import Foundation

public extension Schedule {
    /// The catalog and schedules that `bundle` ships, or the sample lesson when it has no catalog.
    init(bundle: Bundle) {
        func decode<T: Decodable>(_ name: String, as type: T.Type) -> T? {
            bundle.url(forResource: name, withExtension: "json")
                .flatMap { try? Data(contentsOf: $0) }
                .flatMap { try? JSONDecoder().decode(type, from: $0) }
        }
        let catalog = decode("lessons", as: [Lesson].self) ?? []
        self.init(
            lessons: catalog.isEmpty ? [.sample] : catalog,
            collections: decode("schedules", as: [String: [Version]].self) ?? [:],
            // The app bundles the whole word catalog, the widget only its summaries.
            words: decode("catalog", as: [WordLesson].self) ?? decode("word-summaries", as: [WordLesson].self) ?? [],
            wordOrders: decode("word-orders", as: [String: [Version]].self) ?? [:]
        )
    }
}
