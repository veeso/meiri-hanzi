// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi

import android.Manifest
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.provider.Settings.ACTION_SETTINGS
import androidx.activity.compose.BackHandler
import androidx.activity.compose.LocalActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.consumeWindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.isImeVisible
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowLeft
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.DateRange
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.CenterAlignedTopAppBar
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.Scaffold
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.listSaver
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshots.SnapshotStateList
import androidx.compose.runtime.toMutableStateList
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.platform.LocalWindowInfo
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LifecycleResumeEffect
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.compose.LifecycleStartEffect
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import dev.veeso.meirihanzi.data.AppClock
import dev.veeso.meirihanzi.data.Appearance
import dev.veeso.meirihanzi.data.Preferences
import dev.veeso.meirihanzi.data.Settings
import dev.veeso.meirihanzi.feature.history.HistoryGrid
import dev.veeso.meirihanzi.feature.history.HistoryPager
import dev.veeso.meirihanzi.feature.lesson.Lesson
import dev.veeso.meirihanzi.feature.lesson.LessonViewModel
import dev.veeso.meirihanzi.feature.saved.Saved
import dev.veeso.meirihanzi.feature.search.Search
import dev.veeso.meirihanzi.feature.settings.SettingsActions
import dev.veeso.meirihanzi.feature.settings.SettingsSheet
import dev.veeso.meirihanzi.feature.settings.versionName
import dev.veeso.meirihanzi.reminder.ReminderScheduler
import dev.veeso.meirihanzi.review.claimLaunch
import dev.veeso.meirihanzi.review.requestReview
import dev.veeso.meirihanzi.speech.Mandarin
import dev.veeso.meirihanzi.theme.MeiriTheme
import java.io.IOException
import java.time.Duration
import java.time.LocalDate
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

private enum class Tab(val title: String) {
    TODAY("Today"),
    SAVED("Saved"),
    HISTORY("History"),
    SEARCH("Search");

    val tag: String get() = "tab-${title.lowercase()}"
}

/** Wires routes, the lifecycle and the clock. Each screen receives its data and reports actions. */
@Composable
fun Home(opens: Int, model: HomeViewModel) {
    val saved by model.settings.collectAsStateWithLifecycle()
    val settings = saved?.getOrNull()
    val state by model.state.collectAsStateWithLifecycle()
    FollowClock(model::refresh, model::activate)
    AskAboutReminders(settings) { on -> model.edit(daily = true) { setReminder(on) } }
    MeiriTheme(settings?.appearance ?: Appearance.SYSTEM) {
        when (val current = state) {
            is HomeState.Ready -> Study(model, current, opens)
            HomeState.Loading -> Centered { CircularProgressIndicator() }
            HomeState.Failed -> Centered {
                Text("Could not load the lessons.")
                Button(model::load) { Text("Retry") }
            }
        }
        if (model.saveFailed) {
            SaveFailedAlert { model.saveFailed = false }
        }
    }
}

@Composable
private fun Centered(content: @Composable () -> Unit) {
    Scaffold { insets ->
        Box(Modifier.fillMaxSize().padding(insets), Alignment.Center) {
            Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(16.dp)) {
                content()
            }
        }
    }
}

/** Refreshes on a return to the app, at local midnight and when the clock, date or time zone changes. */
@Composable
private fun FollowClock(refresh: () -> Unit, activate: () -> Unit) {
    val context = LocalContext.current
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    // Only a change seen on screen counts as a visit.
    fun changed() {
        refresh()
        if (lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED)) activate()
    }
    DisposableEffect(context) {
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) = changed()
        }
        val changes = IntentFilter().apply {
            addAction(Intent.ACTION_TIME_CHANGED)
            addAction(Intent.ACTION_TIMEZONE_CHANGED)
            addAction(Intent.ACTION_DATE_CHANGED)
        }
        ContextCompat.registerReceiver(context, receiver, changes, ContextCompat.RECEIVER_NOT_EXPORTED)
        onDispose { context.unregisterReceiver(receiver) }
    }
    LifecycleResumeEffect(Unit) {
        refresh()
        activate()
        onPauseOrDispose {}
    }
    LaunchedEffect(Unit) {
        while (true) {
            val now = AppClock.now()
            val midnight = now.toLocalDate().plusDays(1).atStartOfDay(now.zone)
            delay(Duration.between(now, midnight).toMillis() + 1_000)
            changed()
        }
    }
}

/**
 * The first launch asks for notifications once, and allowing them turns the reminder on. Before Android 13
 * there is nothing to ask: the app's notification setting decides.
 */
@Composable
private fun AskAboutReminders(settings: Settings?, decide: (Boolean) -> Unit) {
    val context = LocalContext.current
    var asking by rememberSaveable { mutableStateOf(false) }
    val prompt = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        decide(granted && ReminderScheduler.allowed(context))
    }
    LaunchedEffect(settings?.reminderAsked) {
        if (settings == null || settings.reminderAsked || asking) return@LaunchedEffect
        asking = true
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            prompt.launch(Manifest.permission.POST_NOTIFICATIONS)
        } else {
            decide(ReminderScheduler.allowed(context))
        }
    }
}

/**
 * Counts this launch toward the store review and asks when it is due. Until the first-run reminder
 * decision is made it only counts, so the two system prompts never compete.
 */
@Composable
private fun ReviewOnLaunch(preferences: Preferences, reminderDecided: Boolean, scope: CoroutineScope) {
    val activity = LocalActivity.current ?: return
    LifecycleResumeEffect(activity) {
        var visible = true
        if (claimLaunch()) {
            scope.launch {
                val due = try {
                    preferences.claimReview(AppClock.today().toEpochDay(), activity.versionName())
                } catch (_: IOException) {
                    false
                }
                if (due && reminderDecided && visible) requestReview(activity) { visible }
            }
        }
        onPauseOrDispose { visible = false }
    }
}

/** A tab's pushed routes: spellings, and in History a date below them. */
@Composable
private fun rememberStack(): SnapshotStateList<String> = rememberSaveable(
    saver = listSaver(save = { it.toList() }, restore = { it.toMutableStateList() }),
) { emptyList<String>().toMutableStateList() }

/** Where a screen's position is kept. The History pager keeps one entry whatever date it shows. */
private fun screen(tab: Tab, stack: List<String>, depth: Int): String =
    "$tab/$depth/${if (tab == Tab.HISTORY && depth == 1) "date" else stack.getOrNull(depth - 1)}"

@OptIn(ExperimentalMaterial3Api::class, ExperimentalLayoutApi::class)
@Composable
private fun Study(model: HomeViewModel, state: HomeState.Ready, opens: Int) {
    var tab by rememberSaveable { mutableStateOf(Tab.TODAY) }
    val stacks = Tab.entries.associateWith { rememberStack() }
    val stack = stacks.getValue(tab)
    val route = stack.lastOrNull()
    val catalog = state.schedule.catalog
    var showingSettings by rememberSaveable { mutableStateOf(false) }
    val screens = rememberSaveableStateHolder()
    val lessons: LessonViewModel = viewModel()
    val today = state.days.first()
    // A History entry is a date, with the lessons opened from it above.
    val historyDate = stacks.getValue(Tab.HISTORY).firstOrNull()?.let(LocalDate::parse)
    val historyDay = state.days.firstOrNull { it.date == historyDate }
    // A date that left the window closes.
    LaunchedEffect(historyDate, historyDay) {
        if (historyDate != null && historyDay == null) stacks.getValue(Tab.HISTORY).clear()
    }
    // The lesson on screen, which the bar can save.
    val shown = when {
        tab == Tab.HISTORY && stack.size == 1 -> historyDay?.spelling
        route != null -> route
        tab == Tab.TODAY -> today.spelling
        else -> null
    }
    // Sessions live as long as their lesson stays in a tab.
    val open = stacks.flatMap { (entry, routes) -> routes.mapIndexed { depth, spelling -> "$entry/$depth/$spelling" } }
        .toSet() + "today/${today.spelling}" + "history/$historyDate/${historyDay?.spelling}"
    LaunchedEffect(open) { lessons.retain(open) }
    // So do their positions: a lesson opened again starts at the top.
    val kept = stacks.flatMap { (entry, routes) -> (1..routes.size).map { screen(entry, routes, it) } }.toSet()
    val previous = remember { mutableSetOf<String>() }
    LaunchedEffect(kept) {
        (previous - kept).forEach(screens::removeState)
        previous.clear()
        previous += kept
    }
    BackHandler(stack.isNotEmpty() || tab != Tab.TODAY) {
        if (stack.isEmpty()) tab = Tab.TODAY else stack.removeAt(stack.lastIndex)
    }

    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val mandarin = remember { Mandarin(context) }
    var noVoice by rememberSaveable { mutableStateOf(false) }
    DisposableEffect(mandarin) { onDispose { mandarin.shutdown() } }
    LifecycleStartEffect(mandarin) { onStopOrDispose { mandarin.stop() } }
    // Leaving a lesson cuts off its speech.
    LaunchedEffect(tab, route) { mandarin.stop() }
    // A widget or reminder open drops every pushed lesson, lookup and sheet.
    LaunchedEffect(opens) {
        if (opens == 0) return@LaunchedEffect
        showingSettings = false
        noVoice = false
        stacks.values.forEach { it.clear() }
        model.query = TextFieldValue()
        tab = Tab.TODAY
    }
    val speak: (String) -> Unit = { text -> scope.launch { if (!mandarin.speak(text)) noVoice = true } }
    // Only on Today with nothing over it, so leaving cancels the request.
    if (tab == Tab.TODAY && stack.isEmpty() && !showingSettings && !noVoice && !model.saveFailed) {
        ReviewOnLaunch(model.preferences, state.settings.reminderAsked, scope)
    }

    // On a phone in landscape the keyboard leaves room for the lookup only without the title.
    val short = LocalWindowInfo.current.containerDpSize.run { height < 480.dp && width > height }
    val typing = tab == Tab.SEARCH && stack.isEmpty() && WindowInsets.isImeVisible
    Scaffold(
        contentWindowInsets = WindowInsets.safeDrawing,
        topBar = {
            if (!short || !typing) CenterAlignedTopAppBar(
                title = { Text(title(tab, stack, state)) },
                navigationIcon = {
                    if (stack.isNotEmpty()) {
                        IconButton({ stack.removeAt(stack.lastIndex) }) {
                            Icon(Icons.AutoMirrored.Filled.ArrowBack, "Back")
                        }
                    }
                },
                actions = {
                    if (shown != null) {
                        BookmarkButton(shown in state.settings.bookmarks) { model.edit { toggleBookmark(shown) } }
                    }
                    if (tab == Tab.HISTORY && stack.size == 1) {
                        // Newer on the left, as in the grid.
                        val index = state.days.indexOfFirst { it.date == historyDate }
                        fun show(at: Int) {
                            stack[0] = state.days[at].date.toString()
                        }
                        IconButton({ show(index - 1) }, enabled = index > 0) {
                            Icon(Icons.AutoMirrored.Filled.KeyboardArrowLeft, "Next day")
                        }
                        IconButton({ show(index + 1) }, enabled = index in 0 until state.days.lastIndex) {
                            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, "Previous day")
                        }
                    }
                    if (tab == Tab.TODAY && stack.isEmpty()) {
                        IconButton({ showingSettings = true }) { Icon(Icons.Filled.Settings, "Settings") }
                    }
                },
            )
        },
        bottomBar = {
            NavigationBar {
                Tab.entries.forEach { entry ->
                    NavigationBarItem(
                        selected = entry == tab,
                        // Choosing the current tab again returns to its first screen.
                        onClick = { if (entry == tab) stack.clear() else tab = entry },
                        icon = { TabIcon(entry) },
                        label = { Text(entry.title) },
                        modifier = Modifier.testTag(entry.tag),
                    )
                }
            }
        },
    ) { insets ->
        screens.SaveableStateProvider(screen(tab, stack, stack.size)) {
            val content = Modifier.padding(insets)
            val push: (String) -> Unit = { stack.add(it) }

            @Composable
            fun Open(spelling: String, date: LocalDate?, collection: String?, route: String, modifier: Modifier, active: Boolean = true) {
                val session = lessons.session(route)
                // Another day or collection puts another lesson in the same place, which starts at the top.
                key(date, spelling) {
                    Lesson(spelling, date, collection, catalog, state.settings, session, push, speak, modifier, active)
                }
            }
            when {
                tab == Tab.HISTORY && stack.size == 1 -> historyDate?.let { date ->
                    HistoryPager(state.days, date, { stack[0] = it.toString() }, content) { day, active ->
                        // The spelling too: another collection puts another character on the same date.
                        val key = "history/${day.date}/${day.spelling}"
                        Open(day.spelling, day.date, day.collection, key, Modifier, active)
                    }
                }
                route != null -> Open(route, null, null, "$tab/${stack.lastIndex}/$route", content)
                tab == Tab.TODAY ->
                    Open(today.spelling, today.date, today.collection, "today/${today.spelling}", content)
                tab == Tab.SAVED -> Saved(state.settings.bookmarks, catalog, push, content)
                tab == Tab.HISTORY -> HistoryGrid(state.days, { stack.add(it.toString()) }, content)
                else -> {
                    // The bar's height is already in the insets, and the keyboard covers the bar.
                    val above = content.consumeWindowInsets(insets).imePadding()
                    Search(model.query, { model.query = it }, catalog, push, short, above)
                }
            }
        }
    }

    if (showingSettings) {
        val actions = remember(model, state.schedule) {
            SettingsActions(
                toggleCollection = { model.edit(daily = true) { toggleCollection(it, state.schedule) } },
                setIncludeWords = { model.edit(daily = true) { setIncludeWords(it) } },
                setSpeed = { model.edit { setSpeed(it) } },
                setAutoPlay = { model.edit { setAutoPlay(it) } },
                setAppearance = { model.edit { setAppearance(it) } },
                setReminder = { model.edit(daily = true) { setReminder(it) } },
            )
        }
        SettingsSheet(state.settings, state.selection, actions) { showingSettings = false }
    }
    if (noVoice) {
        MandarinVoiceAlert { noVoice = false }
    }
}

private fun title(tab: Tab, stack: List<String>, state: HomeState.Ready): String {
    if (tab == Tab.HISTORY && stack.size == 1) return ""
    val route = stack.lastOrNull() ?: return when (tab) {
        Tab.TODAY -> "Meiri Hanzi"
        Tab.HISTORY -> "Last 30 days"
        else -> tab.title
    }
    // A lesson opened from a list keeps the list's name; one opened from another lesson names its kind.
    if (stack.size == 1 && (tab == Tab.SAVED || tab == Tab.SEARCH)) return tab.title
    return if (state.schedule.catalog.lesson(route) != null) "Hanzi" else "Word"
}

@Composable
private fun TabIcon(tab: Tab) {
    when (tab) {
        Tab.TODAY -> Icon(painterResource(R.drawable.ic_today), null)
        Tab.SAVED -> Icon(painterResource(R.drawable.ic_bookmark), null)
        Tab.HISTORY -> Icon(Icons.Filled.DateRange, null)
        Tab.SEARCH -> Icon(Icons.Filled.Search, null)
    }
}

@Composable
private fun BookmarkButton(saved: Boolean, onToggle: () -> Unit) {
    val haptics = LocalHapticFeedback.current
    IconButton({
        haptics.performHapticFeedback(HapticFeedbackType.Confirm)
        onToggle()
    }) {
        Icon(
            painterResource(if (saved) R.drawable.ic_bookmark_filled else R.drawable.ic_bookmark),
            if (saved) "Remove bookmark" else "Save lesson",
            tint = MaterialTheme.colorScheme.primary,
        )
    }
}

/** The screen still shows the choice as it was. */
@Composable
private fun SaveFailedAlert(onClose: () -> Unit) {
    AlertDialog(
        onDismissRequest = onClose,
        title = { Text("Change not saved") },
        text = { Text("Your device could not store it. Check that it has free space, then try again.") },
        confirmButton = { TextButton(onClose) { Text("OK") } },
    )
}

/** Explains how to get a voice when speech found none. */
@Composable
private fun MandarinVoiceAlert(onClose: () -> Unit) {
    val context = LocalContext.current
    AlertDialog(
        onDismissRequest = onClose,
        title = { Text("Mandarin voice unavailable") },
        text = {
            Text(
                "Open your device's text-to-speech settings and install the Chinese (China) voice data for " +
                    "your speech engine. Then try again.",
            )
        },
        confirmButton = { TextButton(onClose) { Text("OK") } },
        dismissButton = {
            TextButton({
                onClose()
                val speech = Intent("com.android.settings.TTS_SETTINGS")
                runCatching { context.startActivity(speech) }
                    .onFailure { context.startActivity(Intent(ACTION_SETTINGS)) }
            }) { Text("Open settings") }
        },
    )
}
