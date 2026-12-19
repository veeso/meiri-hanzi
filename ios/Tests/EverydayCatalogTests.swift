import Foundation
@testable import Meiri_Hanzi
import Testing

private final class EverydayBundleMarker: NSObject {}

private func resource(_ name: String) throws -> Data {
    let bundle = Bundle(for: EverydayBundleMarker.self)
    let url = try #require(bundle.url(forResource: name, withExtension: "json"))
    return try Data(contentsOf: url)
}

private func everydayLessons() throws -> [Lesson] {
    try LessonCheck.decodeCatalog(resource("catalog"))
}

private struct Curation: Decodable {
    let anchors: [String: String]
}

struct EverydayCatalogTests {
    @Test func catalogHasThreeThousandShippableLessons() throws {
        let lessons = try everydayLessons()
        #expect(lessons.count == 3000)
        #expect(Set(lessons.map(\.character)).count == 3000)
        #expect(LessonCheck.problems(in: lessons, strokes: nil) == [])
    }

    @Test func starterLessonsKeepTheirWording() throws {
        let lessons = try everydayLessons()
        let byCharacter = Dictionary(uniqueKeysWithValues: lessons.map { ($0.character, $0) })
        for starter in Schedule.shared.lessons {
            #expect(byCharacter[starter.character] == starter)
        }
    }

    @Test func everyTopicAnchorIsSelected() throws {
        let selected = try Set(everydayLessons().map(\.character))
        let curation = try JSONDecoder().decode(Curation.self, from: resource("curation"))
        let missing = curation.anchors.values.flatMap { $0.map(String.init) }.filter { !selected.contains($0) }
        #expect(missing == [])
    }

    @Test(arguments: [("了", "le"), ("着", "zhe"), ("得", "de"), ("都", "dōu"), ("还", "hái")])
    func commonHeteronymsUseTheirEverydayReading(character: String, pinyin: String) throws {
        #expect(try everydayLessons().first { $0.character == character }?.pinyin == pinyin)
    }

    @Test func meaningsHaveNoDictionaryMarkup() throws {
        let markup = ["(", ")", "variant of", "surname", "cant."]
        let flagged = try everydayLessons().filter { lesson in
            lesson.readings.flatMap(\.meanings).contains { meaning in
                markup.contains { meaning.lowercased().contains($0) }
            }
        }.map(\.character)
        #expect(flagged == [])
    }
}
