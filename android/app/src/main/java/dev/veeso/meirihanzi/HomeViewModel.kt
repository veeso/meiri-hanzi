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
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

sealed interface HomeState {
    data object Loading : HomeState

    /** The bundled lessons did not load. No other lesson stands in for them. */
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

    private val today = MutableStateFlow(AppClock.today())
    private val loaded = MutableStateFlow<Result<Schedule>?>(null)

    /** `null` until the saved choices are read, so that a forced appearance never flashes the other one. */
    val settings: StateFlow<Settings?> = preferences.state.stateIn(viewModelScope, SharingStarted.Eagerly, null)

    val state: StateFlow<HomeState> = combine(loaded, preferences.state, today) { result, settings, date ->
        val schedule = result?.getOrNull()
        when {
            result == null -> HomeState.Loading
            schedule == null -> HomeState.Failed
            else -> {
                val selection = schedule.selection(settings.collections)
                HomeState.Ready(schedule, settings, selection, schedule.recent(date, selection, settings.includeWords))
            }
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
            ReminderScheduler.activate(getApplication())
            WidgetRefresh.refresh(getApplication())
        }
    }

    /** Saves a choice. Reminders and widgets follow it at once. */
    fun edit(change: suspend Preferences.() -> Unit) {
        viewModelScope.launch {
            preferences.change()
            activate()
        }
    }
}
