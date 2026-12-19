import Foundation
@testable import Meiri_Hanzi

/// Content checks that keep unfinished lessons out of a release.
enum LessonCheck {
    static let maxMeaningLength = 24
    static let maxWordMeaningLength = 48

    struct CatalogError: Error, CustomStringConvertible {
        let description: String
    }

    /// Decode without the runtime fallback so a malformed entry keeps its location.
    static func decodeCatalog(_ data: Data) throws -> [Lesson] {
        do {
            return try JSONDecoder().decode([Lesson].self, from: data)
        } catch let error as DecodingError {
            let context: DecodingError.Context
            let path: [any CodingKey]
            switch error {
            case let .keyNotFound(key, details):
                context = details
                path = details.codingPath + [key]
            case let .typeMismatch(_, details), let .valueNotFound(_, details), let .dataCorrupted(details):
                context = details
                path = details.codingPath
            @unknown default:
                throw error
            }
            let location = path.reduce("lessons.json") { prefix, key in
                prefix + (key.intValue.map { "[\($0)]" } ?? ".\(key.stringValue)")
            }
            throw CatalogError(description: "\(location): \(context.debugDescription)")
        }
    }

    /// One message per problem, in lesson order. Empty means shippable.
    static func problems(in lessons: [Lesson], strokes: StrokeBook?) -> [String] {
        var seen = Set<String>()
        var found: [String] = []
        for lesson in lessons {
            let c = lesson.character
            if !seen.insert(c).inserted {
                found.append("\(c): duplicate character")
            }
            let scalars = c.unicodeScalars
            if scalars.count != 1 || !scalars.allSatisfy(\.properties.isIdeographic) {
                found.append("\(c): character must be a single Hanzi")
            }
            if lesson.readings.isEmpty {
                found.append("\(c): missing readings")
            }
            for (index, reading) in lesson.readings.enumerated() {
                let n = index + 1
                if !hasPinyinForm(reading.pinyin) {
                    found.append("\(c): reading \(n) has invalid pinyin notation")
                }
                if !hasValidMeanings(reading.meanings) {
                    found.append("\(c): reading \(n) needs one or two distinct short meanings")
                }
                if let override = reading.audioOverride {
                    if override.range(of: #"\A\p{Unified_Ideograph}+\z"#, options: .regularExpression) == nil {
                        found.append("\(c): reading \(n) audio override must contain only Hanzi")
                    }
                } else if index > 0 {
                    found.append("\(c): reading \(n) needs an audio override")
                }
            }
            for (index, word) in lesson.words.enumerated() {
                let n = index + 1
                if isIncomplete(word) {
                    found.append("\(c): word \(n) is incomplete")
                }
                if !isBlank(word.chinese), word.chinese.range(of: #"\A\p{Unified_Ideograph}+\z"#, options: .regularExpression) == nil {
                    found.append("\(c): word \(n) spelling must contain only Hanzi")
                }
                if trimmed(word.english).count > maxWordMeaningLength {
                    found.append("\(c): word \(n) meaning must be at most \(maxWordMeaningLength) characters")
                }
                if !word.chinese.contains(c) {
                    found.append("\(c): word \(n) does not contain \(c)")
                }
            }
            if let sentence = lesson.sentence {
                if isIncomplete(sentence, sentence: true) {
                    found.append("\(c): sentence is incomplete")
                }
                if !sentence.chinese.contains(c) {
                    found.append("\(c): sentence does not contain \(c)")
                }
            }
            if let strokes, strokes.strokes(for: c).isEmpty {
                found.append("\(c): stroke data is missing or broken")
            }
        }
        return found
    }

    /// One message per problem. A missing default collection comes first, then collections in ID order and versions in file order.
    static func scheduleProblems(_ collections: [String: [Schedule.Version]], catalog: [Lesson]) -> [String] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let lessons = Dictionary(catalog.map { ($0.character, $0) }, uniquingKeysWith: { first, _ in first })
        var found: [String] = []
        if collections[Schedule.defaultCollection] == nil {
            found.append("\(Schedule.defaultCollection): missing default collection")
        }
        for id in collections.keys.sorted() {
            let versions = collections[id] ?? []
            if versions.isEmpty {
                found.append("\(id): no versions")
            }
            let schedule = Schedule(lessons: catalog, collections: [id: versions])
            var previous: (start: Date, number: Int)?
            for (index, version) in versions.enumerated() {
                let label = "\(id) v\(index + 1)"
                let start = version.startDate(in: calendar)
                if let start {
                    if let previous, start <= previous.start {
                        found.append("\(label): must start after v\(previous.number)")
                    }
                    previous = (start, index + 1)
                } else {
                    found.append("\(label): start must be a YYYY-MM-DD date")
                }

                if version.order.isEmpty {
                    found.append("\(label): order is empty")
                    continue
                }
                var seen = Set<String>()
                for character in version.order where !seen.insert(character).inserted {
                    found.append("\(label): \(character) appears more than once")
                }
                var reported = Set<String>()
                for character in version.order where lessons[character] == nil && reported.insert(character).inserted {
                    found.append("\(label): \(character) has no lesson")
                }
                // The order repeats, so the last entry also neighbors the first. Two entries share one pair.
                let pairs = version.order.indices.dropLast().map { ($0, $0 + 1) } + (version.order.count > 2 ? [(version.order.count - 1, 0)] : [])
                for (left, right) in pairs {
                    let (a, b) = (version.order[left], version.order[right])
                    guard a != b, let first = lessons[a], let second = lessons[b] else { continue }
                    if tonelessSyllable(first.pinyin) == tonelessSyllable(second.pinyin) {
                        found.append("\(label): \(a) and \(b) sound alike next to each other")
                    }
                }
                // The day before an update still shows the earlier version, so it neighbors the first entry.
                if index > 0, let start {
                    // A missing lesson falls back to the sample and is reported with its own version.
                    guard let before = schedule.days(from: start, offsets: [-1], collection: id, zone: calendar.timeZone).first?.lesson,
                          lessons[before.character] == before,
                          let first = lessons[version.order[0]]
                    else { continue }
                    if before.character == first.character {
                        found.append("\(label): \(first.character) also shows the day before v\(index + 1) starts")
                    } else if tonelessSyllable(before.pinyin) == tonelessSyllable(first.pinyin) {
                        found.append("\(label): \(before.character) and \(first.character) sound alike next to each other")
                    }
                }
            }
        }
        return found
    }

    private static func tonelessSyllable(_ pinyin: String) -> String {
        let scalars = trimmed(pinyin).lowercased().decomposedStringWithCanonicalMapping.unicodeScalars.filter { !toneMarks.contains($0) }
        return String(String.UnicodeScalarView(scalars))
    }

    private static func isBlank(_ text: String) -> Bool {
        text.unicodeScalars.allSatisfy {
            $0.properties.isWhitespace || $0.properties.isDefaultIgnorableCodePoint || $0.properties.generalCategory == .control
        }
    }

    private static func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static let wordPinyin = pinyinPattern(sentence: false)
    private static let sentencePinyin = pinyinPattern(sentence: true)
    // Unicode brackets and quotes, plus ordinary clause punctuation and straight quotes.
    private static let sentencePunctuation = #"\p{Ps}\p{Pe}\p{Pi}\p{Pf}.,!?;:"'，。！？；：、…"#
    private static let toneMarks: Set<Unicode.Scalar> = ["\u{0304}", "\u{0301}", "\u{030C}", "\u{0300}"]

    /// Written Hanyu Pinyin syllables, grouped by onset (https://pinyin.info/romanization/hanyu/basic.html).
    /// No lexical tone restrictions. Handle syllabic nasal interjections and erhua separately.
    private static let pinyinSyllables = Set("""
    a ai an ang ao e ei en eng er ê o ou
    ba bai ban bang bao bei ben beng bi bian biao bie bin bing bo bu
    pa pai pan pang pao pei pen peng pi pian piao pie pin ping po pou pu
    ma mai man mang mao me mei men meng mi mian miao mie min ming miu mo mou mu
    fa fan fang fei fen feng fo fou fu
    da dai dan dang dao de dei den deng di dia dian diao die ding diu dong dou du duan dui dun duo
    ta tai tan tang tao te teng ti tian tiao tie ting tong tou tu tuan tui tun tuo
    na nai nan nang nao ne nei nen neng ni nia nian niang niao nie nin ning niu nong nou nu nuan nun nuo nü nüe
    la lai lan lang lao le lei leng li lia lian liang liao lie lin ling liu lo long lou lu luan lun luo lü lüe
    ga gai gan gang gao ge gei gen geng gong gou gu gua guai guan guang gui gun guo
    ka kai kan kang kao ke ken keng kong kou ku kua kuai kuan kuang kui kun kuo
    ha hai han hang hao he hei hen heng hong hou hu hua huai huan huang hui hun huo
    ji jia jian jiang jiao jie jin jing jiong jiu ju juan jue jun
    qi qia qian qiang qiao qie qin qing qiong qiu qu quan que qun
    xi xia xian xiang xiao xie xin xing xiong xiu xu xuan xue xun
    zha zhai zhan zhang zhao zhe zhei zhen zheng zhi zhong zhou zhu zhua zhuai zhuan zhuang zhui zhun zhuo
    cha chai chan chang chao che chen cheng chi chong chou chu chua chuai chuan chuang chui chun chuo
    sha shai shan shang shao she shei shen sheng shi shou shu shua shuai shuan shuang shui shun shuo
    ran rang rao re ren reng ri rong rou ru rua ruan rui run ruo
    za zai zan zang zao ze zei zen zeng zi zong zou zu zuan zui zun zuo
    ca cai can cang cao ce cen ceng ci cong cou cu cuan cui cun cuo
    sa sai san sang sao se sei sen seng si song sou su suan sui sun suo
    ya yan yang yao ye yi yin ying yo yong you yu yuan yue yun
    wa wai wan wang wei wen weng wo wu
    """.split(whereSeparator: \.isWhitespace).map(String.init))

    private static func pinyinPattern(sentence: Bool) -> NSRegularExpression {
        // Check notation only. An unmarked syllable may be neutral or missing its tone mark.
        let tone = #"[\u0304\u0301\u030C\u0300]"#
        let letter = #"(?:[b-df-hj-lp-tv-z]|[aiomn]\#(tone)?|u\u0308?\#(tone)?|e\u0302?\#(tone)?)"#
        let word = "\(letter)+(?:['’\\-]\(letter)+)*"
        let separator = sentence ? "[ \t\(sentencePunctuation)]+" : "[ \t]+"
        let edges = sentence ? "[\(sentencePunctuation)]*" : ""
        return try! NSRegularExpression(pattern: "\\A\(edges)\(word)(?:\(separator)\(word))*\(edges)\\z")
    }

    private static func hasPinyinForm(_ pinyin: String, sentence: Bool = false) -> Bool {
        let text = trimmed(pinyin).lowercased().decomposedStringWithCanonicalMapping
        let pattern = sentence ? sentencePinyin : wordPinyin
        guard pattern.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil else { return false }
        // Between letters, an apostrophe must introduce a, o or e. Elsewhere, it can be a sentence quote.
        guard text.range(of: #"[a-z\p{M}]['’](?![aoe])[a-z]"#, options: .regularExpression) == nil else { return false }
        // The pattern has already checked which separators are allowed and requires at least one word.
        return text.split(whereSeparator: { !$0.isLetter }).allSatisfy(isPinyinRun)
    }

    /// Accept any legal syllable division; wording and lexical tones remain editorial checks.
    private static func isPinyinRun(_ run: Substring) -> Bool {
        let letters = run.map { letter in
            let scalars = letter.unicodeScalars.filter { !toneMarks.contains($0) }
            return (base: Character(String(String.UnicodeScalarView(scalars))), marked: scalars.count != letter.unicodeScalars.count)
        }
        let spelling = letters.map(\.base)
        let nasalInterjections = ["m": 0, "n": 0, "ng": 0, "hm": 1, "hng": 1]
        if let nucleus = nasalInterjections[String(spelling)] {
            return letters.indices.allSatisfy { !letters[$0].marked || $0 == nucleus }
        }

        var reachable = Array(repeating: false, count: letters.count + 1)
        reachable[0] = true
        for start in letters.indices where reachable[start] {
            // Word-internal syllables beginning with a, o or e need an apostrophe.
            if start > 0, "aoeê".contains(spelling[start]) { continue }
            // A syllable has at most six letters, plus a possible erhua r.
            for end in (start + 1) ... min(start + 7, letters.count) {
                let base = spelling[start ..< end]
                let written = String(base)
                let syllable = base.last == "r" && written != "er" ? String(base.dropLast()) : written
                guard pinyinSyllables.contains(syllable), written != "err" else { continue }

                // A or e takes priority, then o in ou, otherwise the last vowel (including iu/ui).
                let nucleus = base.firstIndex(where: { "aeê".contains($0) })
                    ?? (syllable.hasSuffix("ou") ? base.firstIndex(of: "o") : base.lastIndex(where: { "iouü".contains($0) }))
                if (start ..< end).allSatisfy({ !letters[$0].marked || $0 == nucleus }) {
                    reachable[end] = true
                }
            }
        }
        return reachable[letters.count]
    }

    private static func isIncomplete(_ example: Lesson.Example, sentence: Bool = false) -> Bool {
        isBlank(example.chinese) || isBlank(example.english) || !hasPinyinForm(example.pinyin, sentence: sentence)
    }

    private static func hasValidMeanings(_ meanings: [String]) -> Bool {
        guard (1 ... 2).contains(meanings.count),
              meanings.allSatisfy({ !isBlank($0) && $0.count <= maxMeaningLength })
        else { return false }
        let comparisonKeys = meanings.map { meaning in
            let scalars = meaning.unicodeScalars.filter { !$0.properties.isDefaultIgnorableCodePoint }
            return trimmed(String(String.UnicodeScalarView(scalars))).folding(options: .caseInsensitive, locale: nil)
        }
        return Set(comparisonKeys).count == meanings.count
    }
}
