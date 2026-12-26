// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi

import dev.veeso.meirihanzi.catalog.Catalog
import dev.veeso.meirihanzi.catalog.Example
import dev.veeso.meirihanzi.catalog.Lesson
import dev.veeso.meirihanzi.catalog.Reading
import dev.veeso.meirihanzi.catalog.WordLesson
import dev.veeso.meirihanzi.scheduling.Day
import dev.veeso.meirihanzi.scheduling.ReminderText
import dev.veeso.meirihanzi.scheduling.due
import dev.veeso.meirihanzi.scheduling.remaining
import dev.veeso.meirihanzi.scheduling.reminderDates
import dev.veeso.meirihanzi.scheduling.reminderText
import java.time.Duration
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ReminderTest {
    @Test fun civilHorizonAndLateWake() {
        val zone = ZoneId.of("Europe/Rome")
        val start = LocalDate.of(2026, 3, 27)
        val slots = reminderDates(start, zone)
        assertEquals((1L..30L).map { start.plusDays(it) }, slots.map { it.toLocalDate() })
        assertTrue(slots.all { it.toLocalTime() == LocalTime.of(18, 0) })
        assertEquals(23L, Duration.between(slots[0], slots[1]).toHours())
        val pending = setOf(slots.first().toLocalDate())
        assertTrue(due(slots.first().plusMinutes(35), pending, true))
        assertFalse(due(slots.first().minusMinutes(1), pending, true))
        assertFalse(due(slots.first(), pending, false))
        assertFalse(due(slots.first(), emptySet(), true))
        assertFalse(due(slots[1], pending, true))
    }

    /** A date left pending after its time, delivered or not, would be queued again at once, forever. */
    @Test fun todayLeavesThePendingDatesAtItsTime() {
        val slots = reminderDates(LocalDate.of(2026, 3, 27), ZoneId.of("Europe/Rome"))
        val today = slots[0].toLocalDate()
        val tomorrow = slots[1].toLocalDate()
        val pending = setOf(today.minusDays(1), today, tomorrow)
        assertEquals(setOf(today, tomorrow), remaining(slots[0].minusSeconds(1), pending))
        assertEquals(setOf(tomorrow), remaining(slots[0], pending))
    }

    /** The wording of `ReminderTests.swift`, with and without a common word. */
    @Test fun copyMatchesTheIosReminder() {
        val reading = Reading("xiǎng", listOf("think", "want to"))
        val idea = Example("想法", "xiǎngfa", "idea")
        fun text(catalog: Catalog, spelling: String, isWord: Boolean) =
            reminderText(Day(LocalDate.of(2027, 1, 1), spelling, "everyday", isWord), catalog)
        assertEquals(
            ReminderText("想 is today’s Hanzi", "xiǎng, “think; want to”. You’ll see it in 想法, idea."),
            text(Catalog(listOf(Lesson("想", listOf(reading), listOf(idea)))), "想", false),
        )
        assertEquals(
            ReminderText("想 is today’s Hanzi", "It’s read xiǎng and means “think; want to”."),
            text(Catalog(listOf(Lesson("想", listOf(reading), emptyList()))), "想", false),
        )
        assertEquals(
            ReminderText("学生 is today’s word", "xuéshēng, “student”."),
            text(Catalog(emptyList(), listOf(WordLesson("学生", "xuéshēng", "student"))), "学生", true),
        )
    }
}
