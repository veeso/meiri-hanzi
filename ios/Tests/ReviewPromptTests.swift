// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Meiri_Hanzi
import Testing

struct ReviewPromptTests {
    @Test func launchPolicy() throws {
        var data: Data? = Data([255])
        func launch(_ day: Int, _ version: String = "1.0") throws -> Bool {
            let result = ReviewState.saved(data).launch(day: day, version: version)
            data = try JSONEncoder().encode(result.state)
            return result.request
        }
        for day in [1, 1, 3, 2, 4, 8] {
            #expect(try !launch(day))
        }
        #expect(try !launch(9, ""))
        #expect(try launch(9))
        #expect(try !launch(9, "1.1"))
        #expect(try !launch(128, "1.1"))
        #expect(try !launch(129))
        #expect(try launch(129, "1.1"))
        #expect(try !launch(248, "1.2"))
        #expect(try !launch(300, "1.1"))
    }

    @Test func localDays() throws {
        let zone = try #require(TimeZone(identifier: "Europe/Rome"))
        // 01:30 on January 2 and 00:15 on May 2 in Rome, across the spring clock change.
        let start = try Date("2027-01-02T00:30:00Z", strategy: .iso8601)
        let end = try Date("2027-05-01T22:15:00Z", strategy: .iso8601)
        #expect(ReviewState.dayIndex(end, zone: zone) - ReviewState.dayIndex(start, zone: zone) == 120)
    }
}
