// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi

import dev.veeso.meirihanzi.catalog.Catalog
import dev.veeso.meirihanzi.catalog.Lesson
import dev.veeso.meirihanzi.catalog.Reading
import dev.veeso.meirihanzi.catalog.Version
import dev.veeso.meirihanzi.catalog.WordLesson
import dev.veeso.meirihanzi.scheduling.Schedule
import dev.veeso.meirihanzi.search.Kind
import dev.veeso.meirihanzi.search.search
import java.io.File
import java.time.LocalDate
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** The Kotlin rules against the bundled resources, with values the iOS app shows. */
class ParityTest {
    private val catalog = Catalog.load { name ->
        File(if (name == "catalog.json") "data/words/$name" else "data/runtime/$name").inputStream()
    }
    private val schedule = Schedule(catalog)

    @Test fun datesAndDefaults() {
        val first = LocalDate.of(2026, 1, 1)
        val ids = schedule.selection("unknown,everyday,everyday")
        assertEquals(listOf("everyday"), ids)
        assertEquals(ids, schedule.selection("obsolete"))
        val days = schedule.recent(first.plusDays(1), ids, true)
        assertEquals((0L..29L).map { first.plusDays(1 - it) }, days.map { it.date })
        assertEquals(listOf("猎", "吭声"), days.take(2).map { it.spelling })
        assertEquals("彩", schedule.recent(first.plusDays(1), ids, false).first().spelling)
        assertEquals("猎", schedule.recent(first.plusDays(3000), ids, false).first().spelling)
    }

    /** The dated orders and expected days of the Swift core's cutover tests. */
    @Test fun datedVersionsKeepEarlierDates() {
        fun lessons(vararg characters: String) =
            characters.map { Lesson(it, listOf(Reading("a", listOf("a"))), emptyList()) }
        fun from(start: String, vararg order: String) = Version(start, order.toList())
        val characters = Schedule(
            Catalog(
                lessons("山", "水", "火", "木", "土"),
                collections = mapOf(
                    "everyday" to listOf(from("2026-01-01", "山", "水", "火"), from("2026-03-01", "木", "火", "山", "土")),
                ),
            ),
        )
        val march = characters.recent(LocalDate.of(2026, 3, 2), listOf("everyday"), false)
        assertEquals(listOf("火", "木", "水", "山"), march.take(4).map { it.spelling })

        val words = Schedule(
            Catalog(
                lessons("山", "水", "日"),
                words = listOf("吭声", "打滚", "学生").map { WordLesson(it, "a", "a") },
                collections = mapOf(
                    "everyday" to listOf(from("2026-01-01", "山", "水")),
                    "hsk1" to listOf(from("2026-01-01", "水", "日")),
                ),
                wordOrders = mapOf(
                    "everyday" to listOf(from("2026-01-01", "吭声", "打滚"), from("2026-01-08", "打滚", "吭声")),
                    "hsk1" to listOf(from("2026-01-01", "学生")),
                ),
            ),
        )
        val start = LocalDate.of(2026, 1, 1)
        val ids = words.selection("hsk1,everyday,hsk1")
        val days = (-1L..8L).map { words.recent(start.plusDays(it), ids, true).first() }
        assertEquals(listOf("打滚", "水", "吭声", "山", "学生", "日", "打滚", "水", "水", "打滚"), days.map { it.spelling })
    }

    @Test fun exactReadings() {
        fun find(s: String) = catalog.search(s)
        assertEquals(listOf("银行"), find(" 银行 ").spellings)
        assertTrue("银行" in find("yinhang").spellings)
        assertFalse("银行" in find("yínhang").spellings)
        assertEquals(listOf("háng"), find("hang").hits.single { it.spelling == "行" }.pinyin)
        assertEquals(find("nü").spellings, find("NV").spellings)
        assertFalse("女" in find("nu").spellings)
        assertEquals(find("fēi").spellings, find("fe\u0304i").spellings)
        assertTrue("饥饿" in find("jie").spellings)
        assertEquals(Kind.INVALID, find("ma3").kind)
        assertEquals(Kind.UNKNOWN, find("龘").kind)
        assertEquals(Kind.EMPTY, find(" ").kind)
        assertEquals(Kind.NO_RESULTS, find("xyz").kind)
    }
}
