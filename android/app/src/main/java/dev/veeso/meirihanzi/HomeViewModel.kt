// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi

import android.app.Application
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.text.input.TextFieldValue
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import dev.veeso.meirihanzi.data.AppClock
import dev.veeso.meirihanzi.data.BundledCatalog
import dev.veeso.meirihanzi.data.Preferences
import dev.veeso.meirihanzi.data.Settings
import dev.veeso.meirihanzi.reminder.ReminderScheduler
import dev.veeso.meirihanzi.scheduling.Day
import dev.veeso.meirihanzi.scheduling.Schedule
import dev.veeso.meirihanzi.widget.WidgetRefresh
import java.io.IOException
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

sealed interface HomeState {
    data object Loading : HomeState

    /** The bundled lessons or the saved choices could not be read. Nothing stands in for them. */
    data object Failed : HomeState

    data class Ready(
        val schedule: Schedule,
        val settings: Settings,
        val selection: List<String>,
        /** Today and the 29 days before it, newest first. */
        val days: List<Day>,
    ) : HomeState
}

/** Owns the current date, the learner's choices and the lessons they select. */
class HomeViewModel(application: Application) : AndroidViewModel(application) {
    val preferences = Preferences(application)

    /** The Search field. It lives in memory only: nothing typed there is stored. */
    var query by mutableStateOf(TextFieldValue())

    /** Set when a choice could not be saved, until the learner has read about it. */
    var saveFailed by mutableStateOf(false)

    private val today = MutableStateFlow(AppClock.today())
    private val loaded = MutableStateFlow<Result<Schedule>?>(null)
    private val saved = MutableStateFlow<Result<Settings>?>(null)
    private var reading: Job? = null

    /** `null` until the saved choices are read. A failure stays until [load] reads them again. */
    val settings: StateFlow<Result<Settings>?> = saved

    /** Mixing many collections is slow, so only what picks the lessons rebuilds the days. */
    private val days: Flow<List<Day>?> = combine(
        loaded,
        saved.map { it?.getOrNull()?.run { collections to includeWords } }.distinctUntilChanged(),
        today,
    ) { result, choice, date ->
        val schedule = result?.getOrNull()
        if (schedule == null || choice == null) return@combine null
        val (collections, words) = choice
        schedule.recent(date, schedule.selection(collections), words)
    }

    val state: StateFlow<HomeState> = combine(loaded, saved, days) { result, choices, days ->
        val schedule = result?.getOrNull()
        val settings = choices?.getOrNull()
        when {
            result?.isFailure == true || choices?.isFailure == true -> HomeState.Failed
            schedule == null || settings == null -> HomeState.Loading
            // The lessons have loaded and their days follow.
            days == null -> HomeState.Loading
            else -> HomeState.Ready(schedule, settings, schedule.selection(settings.collections), days)
        }
    }.flowOn(Dispatchers.Default).stateIn(viewModelScope, SharingStarted.Eagerly, HomeState.Loading)

    init {
        load()
    }

    fun load() {
        loaded.value = null
        viewModelScope.launch {
            loaded.value = try {
                Result.success(BundledCatalog.schedule(getApplication()))
            } catch (error: CancellationException) {
                throw error
            } catch (error: Exception) {
                Result.failure(error)
            }
        }
        // Still running unless the last read failed.
        if (reading?.isActive == true) return
        saved.value = null
        reading = viewModelScope.launch {
            try {
                preferences.state.collect { saved.value = Result.success(it) }
            } catch (error: IOException) {
                saved.value = Result.failure(error)
            }
        }
    }

    /** Call when the date may have changed: midnight, a return to the app or a new clock or time zone. */
    fun refresh() {
        today.value = AppClock.today()
    }

    /**
     * The app is on screen: today counts as visited, the reminders move forward and the widgets catch up.
     * Never called for a change that arrives while the app is in the background.
     */
    fun activate() {
        viewModelScope.launch {
            try {
                ReminderScheduler.activate(getApplication())
            } catch (_: IOException) {
                // The dates stay as saved, and the next visit tries again.
            }
            WidgetRefresh.refresh(getApplication())
        }
    }

    /** Saves a choice. Reminders and widgets follow at once when it is a [daily] one, which they depend on. */
    fun edit(daily: Boolean = false, change: suspend Preferences.() -> Unit) {
        viewModelScope.launch {
            try {
                preferences.change()
            } catch (_: IOException) {
                saveFailed = true
                return@launch
            }
            if (daily) activate()
        }
    }
}
