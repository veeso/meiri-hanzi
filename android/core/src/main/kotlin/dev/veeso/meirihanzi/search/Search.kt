// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.search

import dev.veeso.meirihanzi.catalog.Catalog
import dev.veeso.meirihanzi.catalog.Reading
import dev.veeso.meirihanzi.catalog.WordLesson
import dev.veeso.meirihanzi.catalog.toneless
import java.text.Normalizer
import java.util.Locale

/** What the committed text in the Search field resolves to. */
enum class Kind {
    EMPTY,
    /** Anything other than Hanzi or pinyin. */
    INVALID,
    /** A single Hanzi without a lesson. */
    UNKNOWN,
    /** A Hanzi or a whole word, spelled exactly. */
    MATCH,
    /** The characters and then the words read as the typed pinyin, each in catalog order. */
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

/** What can stand between the syllables of a word's pinyin. */
private val separators = setOf(' ', '-', '\'')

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
    if (input.codePointCount(0, input.length) == 1) {
        val lesson = lesson(input) ?: return Results(Kind.UNKNOWN, input)
        return Results(Kind.MATCH, input, listOf(Hit(lesson.character, lesson.readings.take(1))))
    }
    val word = word(input) ?: return Results(Kind.NO_RESULTS, input)
    return Results(Kind.MATCH, input, listOf(word.hit()))
}

private fun Catalog.pinyin(input: String, query: String, toneless: String, letters: String): Results {
    // A tone mark asks for those tones only. Without one, every tone matches.
    val isMarked = query != toneless
    // Separators must stand where the catalog puts them. Without any, the query matches joined syllables.
    val isSeparated = toneless != letters
    // zhuang is the longest syllable.
    val characters = if (letters.length > 6) {
        emptyList()
    } else {
        lessons.mapNotNull { lesson ->
            val readings = lesson.readings.filter {
                if (isMarked) {
                    composed(it.pinyin.lowercase(Locale.ROOT)) == query
                } else {
                    composed(toneless(it.pinyin)) == query
                }
            }
            if (readings.isEmpty()) null else Hit(lesson.character, readings)
        }
    }
    val matching = words.filter { word ->
        // Most words fail on length, which spares folding the whole catalog on every keystroke.
        if (word.pinyin.count { it.isLetter() } != letters.length) return@filter false
        var reading = folded(word.pinyin)
        if (!isMarked) reading = toneless(reading)
        if (!isSeparated) reading = reading.filterNot { it in separators }
        composed(reading) == query
    }
    val hits = characters + matching.map { it.hit() }
    return when {
        hits.isNotEmpty() -> Results(Kind.PINYIN, input, hits)
        isSeparated -> Results(Kind.INVALID, input)
        else -> Results(Kind.NO_RESULTS, input)
    }
}

private fun WordLesson.hit() = Hit(chinese, listOf(Reading(pinyin, listOf(english))))

private fun composed(text: String): String = Normalizer.normalize(text, Normalizer.Form.NFC)

/** Lowercase with straight apostrophes, as a keyboard may type a curly one. */
private fun folded(pinyin: String): String = pinyin.lowercase(Locale.ROOT).replace('’', '\'')
