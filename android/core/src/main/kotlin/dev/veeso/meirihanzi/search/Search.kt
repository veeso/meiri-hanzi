// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.search

import dev.veeso.meirihanzi.catalog.Catalog
import dev.veeso.meirihanzi.catalog.Reading
import dev.veeso.meirihanzi.catalog.WordLesson
import dev.veeso.meirihanzi.catalog.composed
import dev.veeso.meirihanzi.catalog.folded
import dev.veeso.meirihanzi.catalog.separators
import dev.veeso.meirihanzi.catalog.toneless

/** What the committed text in the Search field resolves to. */
enum class Kind {
    EMPTY,
    /** Anything other than Hanzi or pinyin. */
    INVALID,
    /** A single Hanzi without a lesson that starts no word. */
    UNKNOWN,
    /** The Hanzi or word spelled exactly, then the words whose spelling starts with it. */
    MATCH,
    /** Words whose spelling starts with the typed Hanzi, none spelled exactly so. */
    PREFIX,
    /**
     * What is read exactly as the typed pinyin, then what starts with it. Each group lists characters and
     * then words, in catalog order.
     */
    PINYIN,
    /** Hanzi or pinyin that no lesson matches. */
    NO_RESULTS,
}

/** A character with only its readings that match, in lesson order, or a word and its one reading. */
data class Hit(val spelling: String, val readings: List<Reading>) {
    val pinyin: List<String> get() = readings.map { it.pinyin }
}

/** [text] is the trimmed input, for the messages that quote it. */
data class Results(val kind: Kind, val text: String, val hits: List<Hit> = emptyList()) {
    val spellings: List<String> get() = hits.map { it.spelling }
}

/** Looks up Hanzi or pinyin in the whole catalog, whatever the date or selected collections. */
fun Catalog.search(text: String): Results {
    val input = text.trim { it.isWhitespace() || Character.isSpaceChar(it) }
    // Composed first, so ü typed as u plus a diaeresis is one letter. Pinyin has no v, which stands for ü
    // as on Chinese keyboards.
    val query = composed(folded(composed(input))).replace('v', 'ü')
    val toneless = composed(toneless(query))
    val letters = toneless.filterNot { it in separators }
    return when {
        input.isEmpty() -> Results(Kind.EMPTY, input)
        input.codePoints().allMatch(Character::isIdeographic) -> hanzi(input)
        letters.isNotEmpty() && letters.all { it in 'a'..'z' || it == 'ü' } -> pinyin(input, query, toneless, letters)
        else -> Results(Kind.INVALID, input)
    }
}

private fun Catalog.hanzi(input: String): Results {
    val isCharacter = input.codePointCount(0, input.length) == 1
    val exact = if (isCharacter) {
        lesson(input)?.let { Hit(it.character, it.readings.take(1)) }
    } else {
        word(input)?.hit()
    }
    val longer = words.filter { it.chinese != input && it.chinese.startsWith(input) }.map { it.hit() }
    return when {
        exact != null -> Results(Kind.MATCH, input, listOf(exact) + longer)
        longer.isNotEmpty() -> Results(Kind.PREFIX, input, longer)
        isCharacter -> Results(Kind.UNKNOWN, input)
        else -> Results(Kind.NO_RESULTS, input)
    }
}

private fun Catalog.pinyin(input: String, query: String, toneless: String, letters: String): Results {
    // A tone mark asks for those tones only. Without one, every tone matches.
    val isMarked = query != toneless
    // Separators must stand where the catalog puts them. Without any, the query matches joined syllables.
    val isSeparated = toneless != letters
    val exact = mutableListOf<Hit>()
    val partial = mutableListOf<Hit>()
    // zhuang is the longest syllable.
    if (letters.length <= 6) {
        for ((index, lesson) in lessons.withIndex()) {
            var isExact = false
            val readings = lesson.readings.filterIndexed { position, _ ->
                val spelled = characterKeys[index][position].spelled(isMarked, isSeparated)
                if (spelled == query) isExact = true
                spelled.startsWith(query)
            }
            if (readings.isNotEmpty()) (if (isExact) exact else partial).add(Hit(lesson.character, readings))
        }
    }
    for ((index, word) in words.withIndex()) {
        val spelled = wordKeys[index].spelled(isMarked, isSeparated)
        if (spelled == query) {
            exact.add(word.hit())
        } else if (spelled.startsWith(query)) {
            partial.add(word.hit())
        }
    }
    val hits = exact + partial
    return when {
        hits.isNotEmpty() -> Results(Kind.PINYIN, input, hits)
        isSeparated -> Results(Kind.INVALID, input)
        else -> Results(Kind.NO_RESULTS, input)
    }
}

private fun WordLesson.hit() = Hit(chinese, listOf(Reading(pinyin, listOf(english))))
