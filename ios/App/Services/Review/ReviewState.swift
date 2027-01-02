// SPDX-License-Identifier: MPL-2.0

import Foundation

/// Decides when a launch asks for a store review: on the fifth day the app was opened, then only
/// on another version at least 120 days after the last attempt.
struct ReviewState: Codable {
    private static let launchDays = 5
    private static let cooldownDays = 120

    /// Distinct launch days, up to five.
    var count = 0
    /// The latest counted day, and from the fifth the day of the last attempt.
    var day: Int?
    /// The version of the last attempt.
    var version: String?

    /// Missing, malformed or inconsistent records read as fresh.
    static func saved(_ data: Data?) -> Self {
        guard let data, let state = try? JSONDecoder().decode(Self.self, from: data), state.day != nil else { return Self() }
        return switch state.count {
        case 1 ..< launchDays where state.version == nil: state
        case launchDays where state.version?.allSatisfy(\.isWhitespace) == false: state
        default: Self()
        }
    }

    /// Whole days from 1970-01-01 to the date's local calendar day.
    static func dayIndex(_ date: Date, zone: TimeZone) -> Int {
        var local = Calendar(identifier: .gregorian)
        local.timeZone = zone
        var utc = local
        utc.timeZone = .gmt
        // Every day has 24 hours in UTC, so daylight saving cannot shift the count.
        let midnight = utc.date(from: local.dateComponents([.year, .month, .day], from: date)) ?? date
        return Int((midnight.timeIntervalSince1970 / 86400).rounded(.down))
    }

    /// The state after a launch on `today`, and whether to ask for a review.
    func launch(day today: Int, version current: String) -> (state: Self, request: Bool) {
        guard !current.allSatisfy(\.isWhitespace) else { return (self, false) }
        if let day {
            let counts = count < Self.launchDays ? today > day : current != version && today - day >= Self.cooldownDays
            guard counts else { return (self, false) }
        }
        let next = min(count + 1, Self.launchDays)
        let request = next == Self.launchDays
        return (Self(count: next, day: today, version: request ? current : nil), request)
    }
}
