// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Meiri_Hanzi
@testable import MeiriHanziCore
import Testing

struct SavedCharactersTests {
    @Test func restoresOnlyKnownUniqueCharactersInStoredOrder() {
        let schedule = Schedule.shared
        #expect(SavedCharacters.selection(saved: nil, schedule: schedule).isEmpty)
        #expect(SavedCharacters.selection(saved: "", schedule: schedule).isEmpty)
        let raw = "山,unknown,行,,山,学,行"
        #expect(SavedCharacters.selection(saved: raw, schedule: schedule) == ["山", "行", "学"])
        #expect(schedule.catalog.lesson(for: "unknown") == nil)
        #expect(schedule.catalog.lesson(for: "行")?.gloss == "go; okay")
    }

    @Test func restoresSavedWordsAmongTheCharacters() {
        // 蜗牛 has no word lesson, because 蜗 has no Hanzi lesson.
        let raw = "山,学生,蜗牛,行,学生,一丝不苟"
        #expect(SavedCharacters.selection(saved: raw, schedule: .shared) == ["山", "学生", "行", "一丝不苟"])
    }

    @Test func resavingMovesOnlyThatCharacterToTheFront() {
        var ids = ["学", "行", "山"]
        SavedCharacters.toggle("行", in: &ids)
        #expect(ids == ["学", "山"])
        SavedCharacters.toggle("行", in: &ids)
        #expect(ids == ["行", "学", "山"])
    }
}
