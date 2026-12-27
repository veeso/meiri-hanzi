// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.catalog

import java.io.InputStream
import java.text.Normalizer
import java.util.Locale
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

@Serializable
data class Reading(
    @SerialName("pinyin") val pinyin: String,
    @SerialName("meanings") val meanings: List<String>,
    /** Hanzi the voice speaks instead of the character, for an alternative reading. */
    @SerialName("audioOverride") val audioOverride: String? = null,
)

/** A common word or an example sentence. */
@Serializable
data class Example(
    @SerialName("chinese") val chinese: String,
    @SerialName("pinyin") val pinyin: String,
    @SerialName("english") val english: String,
)

@Serializable
data class Lesson(
    @SerialName("character") val character: String,
    /** The primary reading comes first. */
    @SerialName("readings") val readings: List<Reading>,
    @SerialName("words") val words: List<Example>,
    @SerialName("sentence") val sentence: Example? = null,
) {
    val pinyin: String get() = readings.firstOrNull()?.pinyin.orEmpty()
    val gloss: String get() = readings.firstOrNull()?.meanings?.joinToString("; ").orEmpty()

    companion object {
        /** What a schedule entry without a lesson shows. */
        val SAMPLE = Lesson("想", listOf(Reading("xiǎng", listOf("think", "want to"))), emptyList())
    }
}

/** A whole-word lesson from the bundled word catalog. */
@Serializable
data class WordLesson(
    @SerialName("chinese") val chinese: String,
    @SerialName("pinyin") val pinyin: String,
    @SerialName("english") val english: String,
    /** The HSK level of the whole word, `null` for Everyday Chinese. */
    @SerialName("hsk") val hsk: String? = null,
    @SerialName("sentence") val sentence: Example? = null,
) {
    val collection: String get() = hsk?.let { "hsk$it" } ?: "everyday"

    /** One entry per position, so a repeated character appears twice. */
    val characters: List<String>
        get() = chinese.codePoints().toArray().map { String(Character.toChars(it)) }
}

/** One ordered list of characters or words that applies from a local start date. */
@Serializable
data class Version(
    /** A local Gregorian date written `YYYY-MM-DD`. */
    @SerialName("start") val start: String,
    @SerialName("order") val order: List<String>,
)

/** The bundled lessons, words and daily orders, looked up by spelling whatever the date. */
class Catalog(
    val lessons: List<Lesson>,
    val words: List<WordLesson> = emptyList(),
    /** Collection ID to its versions, oldest first. */
    val collections: Map<String, List<Version>> = emptyMap(),
    /** Collection ID to the dated orders of its words, oldest first. */
    val wordOrders: Map<String, List<Version>> = emptyMap(),
) {
    private val lessonsByCharacter = lessons.asReversed().associateBy { it.character }
    private val wordsBySpelling = words.asReversed().associateBy { it.chinese }

    /**
     * Pinyin of each reading and word ready to compare, prepared on the first pinyin search so that other
     * uses never pay for it.
     */
    internal val characterKeys by lazy { lessons.map { lesson -> lesson.readings.map { Keys(it.pinyin) } } }
    internal val wordKeys by lazy { words.map { Keys(it.pinyin) } }

    fun lesson(character: String): Lesson? = lessonsByCharacter[character]

    fun word(spelling: String): WordLesson? = wordsBySpelling[spelling]

    companion object {
        private val json = Json { ignoreUnknownKeys = true }

        /** Reads the shared resources, each opened by its file name. */
        fun load(open: (String) -> InputStream): Catalog {
            fun text(name: String) = open(name).bufferedReader().use { it.readText() }
            return Catalog(
                lessons = json.decodeFromString(text("lessons.json")),
                words = json.decodeFromString(text("catalog.json")),
                collections = json.decodeFromString(text("schedules.json")),
                wordOrders = json.decodeFromString(text("word-orders.json")),
            )
        }
    }
}

private val toneMarks = setOf('̄', '́', '̌', '̀')

/** Lowercase without tone marks, decomposed. The diaeresis stays, so nǚ never equals nu. */
fun toneless(pinyin: String): String =
    Normalizer.normalize(pinyin.trim().lowercase(Locale.ROOT), Normalizer.Form.NFD)
        .filterNot { it in toneMarks }

/** The primary reading without tone marks, so sound-alike characters compare equal. */
val Lesson.syllable: String get() = toneless(pinyin)

/** What can stand between the syllables of a word's pinyin. */
internal val separators = setOf(' ', '-', '\'')

/**
 * One reading as the queries it can start: with or without tone marks, and with the catalog's separators or
 * joined.
 */
internal class Keys(pinyin: String) {
    private val marked = composed(folded(pinyin))
    private val toneless = composed(toneless(marked))
    private val joinedMarked = joined(marked)
    private val joinedToneless = joined(toneless)

    fun spelled(isMarked: Boolean, isSeparated: Boolean): String = when {
        isMarked -> if (isSeparated) marked else joinedMarked
        else -> if (isSeparated) toneless else joinedToneless
    }
}

private fun joined(key: String): String =
    if (key.any { it in separators }) key.filterNot { it in separators } else key

internal fun composed(text: String): String = Normalizer.normalize(text, Normalizer.Form.NFC)

/** Lowercase with straight apostrophes, as a keyboard may type a curly one. */
internal fun folded(pinyin: String): String = pinyin.lowercase(Locale.ROOT).replace('’', '\'')
