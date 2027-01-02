// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.data

import android.content.Context
import androidx.datastore.core.handlers.ReplaceFileCorruptionHandler
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.emptyPreferences
import androidx.datastore.preferences.core.intPreferencesKey
import androidx.datastore.preferences.core.longPreferencesKey
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.core.stringSetPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import dev.veeso.meirihanzi.review.ReviewState
import dev.veeso.meirihanzi.scheduling.Schedule
import java.time.LocalDate
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

enum class StrokeSpeed(val label: String, val secondsPerStroke: Double) {
    SLOW("Slow", 1.2),
    NORMAL("Normal", 0.8),
    FAST("Fast", 0.5),
}

enum class Appearance(val label: String) {
    SYSTEM("System"),
    LIGHT("Light"),
    DARK("Dark"),
}

/** The learner's choices, shared by the app, the widgets and the reminder. */
data class Settings(
    /** Comma-separated collection IDs as saved; `Schedule.selection` reads them. */
    val collections: String? = null,
    val includeWords: Boolean = true,
    val speed: StrokeSpeed = StrokeSpeed.NORMAL,
    val autoPlay: Boolean = false,
    val appearance: Appearance = Appearance.SYSTEM,
    /** Saved characters and words, newest first, each once. */
    val bookmarks: List<String> = emptyList(),
    val reminder: Boolean = false,
    /** Whether the first launch already decided the reminder. */
    val reminderAsked: Boolean = false,
    /** Dates still to be reminded of. Reminders record no day the app was opened. */
    val pendingReminders: Set<LocalDate> = emptySet(),
)

private val Context.store by preferencesDataStore(
    name = "settings",
    corruptionHandler = ReplaceFileCorruptionHandler { emptyPreferences() },
)

class Preferences(context: Context) {
    private val store = context.applicationContext.store

    /** Missing and obsolete values read as the default. */
    val state: Flow<Settings> = store.data.map { saved ->
        Settings(
            collections = saved[COLLECTIONS],
            includeWords = saved[INCLUDE_WORDS] ?: true,
            speed = StrokeSpeed.entries.firstOrNull { it.name == saved[SPEED] } ?: StrokeSpeed.NORMAL,
            autoPlay = saved[AUTO_PLAY] ?: false,
            appearance = Appearance.entries.firstOrNull { it.name == saved[APPEARANCE] } ?: Appearance.SYSTEM,
            bookmarks = spellings(saved[BOOKMARKS]),
            reminder = saved[REMINDER] ?: false,
            reminderAsked = saved[REMINDER_ASKED] ?: false,
            pendingReminders = saved[PENDING].orEmpty()
                .mapNotNull { runCatching { LocalDate.parse(it) }.getOrNull() }
                .toSet(),
        )
    }

    /** Adds or removes one collection in one atomic edit, so that quick taps all count. The last one stays. */
    suspend fun toggleCollection(id: String, schedule: Schedule) {
        store.edit {
            val selected = schedule.selection(it[COLLECTIONS])
            val changed = if (id in selected) selected - id else selected + id
            if (changed.isNotEmpty()) it[COLLECTIONS] = changed.joinToString(",")
        }
    }

    suspend fun setIncludeWords(include: Boolean) {
        store.edit { it[INCLUDE_WORDS] = include }
    }

    suspend fun setSpeed(speed: StrokeSpeed) {
        store.edit { it[SPEED] = speed.name }
    }

    suspend fun setAutoPlay(autoPlay: Boolean) {
        store.edit { it[AUTO_PLAY] = autoPlay }
    }

    suspend fun setAppearance(appearance: Appearance) {
        store.edit { it[APPEARANCE] = appearance.name }
    }

    suspend fun setReminder(on: Boolean) {
        store.edit {
            it[REMINDER] = on
            it[REMINDER_ASKED] = true
        }
    }

    suspend fun setPendingReminders(dates: Set<LocalDate>) {
        store.edit { it[PENDING] = dates.map(LocalDate::toString).toSet() }
    }

    /** Removes a saved character or word, or puts a new one first, in one atomic edit. */
    suspend fun toggleBookmark(spelling: String) {
        store.edit {
            val saved = spellings(it[BOOKMARKS])
            val changed = if (spelling in saved) saved - spelling else listOf(spelling) + saved
            it[BOOKMARKS] = changed.joinToString(",")
        }
    }

    /** Counts a launch toward the store review, saves the outcome and returns whether to ask now. */
    internal suspend fun claimReview(day: Long, version: String): Boolean {
        var request = false
        store.edit {
            val saved = ReviewState.saved(it[REVIEW_COUNT], it[REVIEW_DAY], it[REVIEW_VERSION])
            val (next, due) = saved.launch(day, version)
            request = due
            if (next == saved) return@edit
            it[REVIEW_COUNT] = next.count
            next.day?.let { counted -> it[REVIEW_DAY] = counted }
            next.version?.let { asked -> it[REVIEW_VERSION] = asked } ?: it.remove(REVIEW_VERSION)
        }
        return request
    }

    private fun spellings(saved: String?) = saved.orEmpty().split(',').filter { it.isNotEmpty() }.distinct()

    private companion object {
        val COLLECTIONS = stringPreferencesKey("collection")
        val INCLUDE_WORDS = booleanPreferencesKey("includeWordsInDailyLessons")
        val SPEED = stringPreferencesKey("strokeSpeed")
        val AUTO_PLAY = booleanPreferencesKey("strokeAutoPlay")
        val APPEARANCE = stringPreferencesKey("appearance")
        val BOOKMARKS = stringPreferencesKey("savedCharacters")
        val REMINDER = booleanPreferencesKey("dailyReminder")
        val REMINDER_ASKED = booleanPreferencesKey("reminderAsked")
        val PENDING = stringSetPreferencesKey("pendingReminders")
        val REVIEW_COUNT = intPreferencesKey("reviewCount")
        val REVIEW_DAY = longPreferencesKey("reviewDay")
        val REVIEW_VERSION = stringPreferencesKey("reviewVersion")
    }
}
