// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.scheduling

import dev.veeso.meirihanzi.catalog.Catalog
import dev.veeso.meirihanzi.catalog.Lesson
import dev.veeso.meirihanzi.catalog.Version
import dev.veeso.meirihanzi.catalog.syllable
import java.time.LocalDate
import java.time.format.DateTimeParseException
import java.time.temporal.ChronoUnit

/** What one date teaches: a character or a whole word, and the collection that supplied it. */
data class Day(val date: LocalDate, val spelling: String, val collection: String, val isWord: Boolean)

/** A collection a learner can choose. */
data class StudyCollection(val id: String, val name: String)

/** The daily selection. Matches `Schedule.swift`, so both apps show the same lesson on a date. */
class Schedule(val catalog: Catalog) {
    /** The saved comma-separated collection IDs that still ship, in menu order, otherwise the default. */
    fun selection(saved: String?): List<String> =
        shipped(saved.orEmpty().split(',').filter { it.isNotEmpty() })

    /** [date] and the 29 days before it, newest first. */
    fun recent(date: LocalDate, ids: List<String>, words: Boolean): List<Day> =
        days(date, (0L..29L).map { date.minusDays(it) }, ids, words)

    /** [date] and the seven days after it. */
    fun upcoming(date: LocalDate, ids: List<String>, words: Boolean): List<Day> =
        days(date, (0L..7L).map { date.plusDays(it) }, ids, words)

    /** The shipped collections among [ids], once each, in menu order; the default when none remain. */
    private fun shipped(ids: List<String>): List<String> {
        val menu = COLLECTIONS.map { it.id }
        fun rank(id: String) = menu.indexOf(id).let { if (it < 0) menu.size else it }
        return ids.toSet()
            .filter { it in catalog.collections }
            .sortedWith(compareBy<String> { rank(it) }.thenBy { it })
            .ifEmpty { listOf(DEFAULT_COLLECTION) }
    }

    private data class Entry(val spelling: String, val collection: String, val isWord: Boolean = false)

    private data class Dated(val start: LocalDate, val order: List<String>)

    private data class Source(val id: String, val versions: List<Dated>)

    private data class Mix(val start: LocalDate, val entries: List<Entry>)

    private fun days(today: LocalDate, dates: List<LocalDate>, ids: List<String>, words: Boolean): List<Day> {
        val selection = shipped(ids)
        val characters = sources(selection, catalog.collections) { true }
        val spellings = if (words) {
            sources(selection, catalog.wordOrders) { catalog.word(it) != null }
        } else {
            emptyList()
        }
        // One mix per tuple of applicable versions, which most dates share.
        val mixes = mutableMapOf<List<List<Int>>, Mix>()
        return dates.map { day ->
            val picks = listOf(characters, spellings).map { sources ->
                sources.map { source -> source.versions.indexOfLast { it.start <= day }.coerceAtLeast(0) }
            }
            if (characters.isEmpty()) {
                return@map Day(day, Lesson.SAMPLE.character, selection.first(), false)
            }
            val mix = mixes.getOrPut(picks) {
                val chosen = characters.zip(picks[0]) { source, pick -> source.id to source.versions[pick] }
                val chosenWords = spellings.zip(picks[1]) { source, pick -> source.id to source.versions[pick] }
                Mix(
                    start = (chosen + chosenWords).maxOf { it.second.start },
                    entries = interleaved(
                        listOf(
                            mixedOrder(chosen.map { it.first to it.second.order }),
                            interleaved(
                                chosenWords.map { (id, version) -> version.order.map { Entry(it, id, true) } },
                            ),
                        ),
                    ),
                )
            }
            val elapsed = ChronoUnit.DAYS.between(mix.start, day)
            val entry = mix.entries[Math.floorMod(elapsed, mix.entries.size.toLong()).toInt()]
            val known = entry.isWord || catalog.lesson(entry.spelling) != null
            Day(day, if (known) entry.spelling else Lesson.SAMPLE.character, entry.collection, entry.isWord)
        }
    }

    /** The usable dated orders of each selected collection that has one. */
    private fun sources(
        selection: List<String>,
        orders: Map<String, List<Version>>,
        isKnown: (String) -> Boolean,
    ): List<Source> = selection.mapNotNull { id ->
        val versions = orders[id].orEmpty().mapNotNull { version ->
            val order = version.order.filter(isKnown)
            val start = startDate(version.start)
            if (order.isEmpty() || start == null) null else Dated(start, order)
        }
        if (versions.isEmpty()) null else Source(id, versions)
    }

    /** `null` when [text] is not a real date such as `2026-02-30`. */
    private fun startDate(text: String): LocalDate? {
        if (!DATE.matches(text)) return null
        return try {
            LocalDate.parse(text)
        } catch (_: DateTimeParseException) {
            null
        }
    }

    /** Merge the orders of the selected collections, given in menu order, into one. */
    private fun mixedOrder(orders: List<Pair<String, List<String>>>): List<Entry> {
        val claimed = mutableSetOf<String>()
        // A character belongs to the last selected collection that lists it.
        val owned = orders.asReversed().map { (id, order) ->
            val kept = order.filterNot { it in claimed }
            claimed += kept
            kept.map { Entry(it, id) }
        }.asReversed()
        return interleaved(owned) { next, previous ->
            val syllable = catalog.lesson(previous.spelling)?.syllable
            syllable != null && catalog.lesson(next.spelling)?.syllable == syllable
        }
    }

    /**
     * Spread the streams over one order in proportion to their sizes, ties going to the earlier stream.
     * A head that [clashes] with the previous pick waits while another one does not.
     */
    private fun interleaved(
        streams: List<List<Entry>>,
        clashes: (Entry, Entry) -> Boolean = { _, _ -> false },
    ): List<Entry> {
        val filled = streams.filter { it.isNotEmpty() }
        if (filled.size <= 1) return filled.firstOrNull().orEmpty()
        val total = filled.sumOf { it.size }
        val heads = IntArray(filled.size)
        val merged = ArrayList<Entry>(total)
        while (merged.size < total) {
            // Entry j of n sorts at (2j + 1) / 2n; compare the fractions by cross-multiplying.
            val candidates = filled.indices.filter { heads[it] < filled[it].size }.sortedWith { a, b ->
                val left = (2L * heads[a] + 1) * 2 * filled[b].size
                val right = (2L * heads[b] + 1) * 2 * filled[a].size
                if (left == right) a.compareTo(b) else left.compareTo(right)
            }
            val previous = merged.lastOrNull()
            val pick = candidates.firstOrNull { previous == null || !clashes(filled[it][heads[it]], previous) }
                ?: candidates.first()
            merged += filled[pick][heads[pick]]
            heads[pick] += 1
        }
        return merged
    }

    companion object {
        const val DEFAULT_COLLECTION = "everyday"

        /** Every collection a learner can choose, in menu order. */
        val COLLECTIONS = listOf(
            StudyCollection(DEFAULT_COLLECTION, "Everyday Chinese"),
            StudyCollection("hsk1", "HSK 1"),
            StudyCollection("hsk2", "HSK 2"),
            StudyCollection("hsk3", "HSK 3"),
            StudyCollection("hsk4", "HSK 4"),
            StudyCollection("hsk5", "HSK 5"),
            StudyCollection("hsk6", "HSK 6"),
            StudyCollection("hsk7-9", "HSK 7–9"),
        )

        fun collectionName(id: String): String = COLLECTIONS.firstOrNull { it.id == id }?.name.orEmpty()

        private val DATE = Regex("[0-9]{4}-[0-9]{2}-[0-9]{2}")
    }
}
