// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.scheduling

import dev.veeso.meirihanzi.catalog.Catalog
import dev.veeso.meirihanzi.catalog.Lesson
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import java.time.ZonedDateTime

/** The local time of the daily reminder. */
val REMINDER_TIME: LocalTime = LocalTime.of(18, 0)

/** Reminders cover tomorrow through this many days ahead. */
const val REMINDER_DAYS = 30L

/** When each of the next 30 days reminds, starting tomorrow. */
fun reminderDates(today: LocalDate, zone: ZoneId): List<ZonedDateTime> =
    (1..REMINDER_DAYS).map { today.plusDays(it).atTime(REMINDER_TIME).atZone(zone) }

/**
 * Whether to notify at [now]. Only today's pending reminder counts, however late the device wakes up, so an
 * earlier day's lesson is never delivered.
 */
fun due(now: ZonedDateTime, pending: Set<LocalDate>, enabled: Boolean): Boolean =
    enabled && now.toLocalDate() in pending && !now.toLocalTime().isBefore(REMINDER_TIME)

/**
 * The dates still to be reminded of after a run at [now]. Today goes once its time has come, whether or
 * not a notification showed: kept, it would be queued again with no delay.
 */
fun remaining(now: ZonedDateTime, pending: Set<LocalDate>): Set<LocalDate> {
    val today = now.toLocalDate()
    val passed = !now.toLocalTime().isBefore(REMINDER_TIME)
    return pending.filter { it.isAfter(today) || it == today && !passed }.toSet()
}

data class ReminderText(val title: String, val body: String)

/** The notification for [day], worded as on iOS. */
fun reminderText(day: Day, catalog: Catalog): ReminderText {
    val word = if (day.isWord) catalog.word(day.spelling) else null
    if (word != null) {
        return ReminderText("${word.chinese} is today’s word", "${word.pinyin}, “${word.english}”.")
    }
    val lesson = catalog.lesson(day.spelling) ?: Lesson.SAMPLE
    val common = lesson.words.firstOrNull()
    val body = if (common != null) {
        "${lesson.pinyin}, “${lesson.gloss}”. You’ll see it in ${common.chinese}, ${common.english}."
    } else {
        "It’s read ${lesson.pinyin} and means “${lesson.gloss}”."
    }
    return ReminderText("${lesson.character} is today’s Hanzi", body)
}
