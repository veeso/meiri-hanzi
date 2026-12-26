// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.feature.settings

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.net.Uri
import android.widget.Toast
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.selection.toggleable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat
import androidx.lifecycle.compose.LifecycleResumeEffect
import dev.veeso.meirihanzi.data.Appearance
import dev.veeso.meirihanzi.data.Settings
import dev.veeso.meirihanzi.data.StrokeData
import dev.veeso.meirihanzi.data.StrokeSpeed
import dev.veeso.meirihanzi.reminder.ReminderScheduler
import dev.veeso.meirihanzi.scheduling.Schedule
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** What the learner can change from the sheet. */
class SettingsActions(
    val setCollections: (List<String>) -> Unit,
    val setIncludeWords: (Boolean) -> Unit,
    val setSpeed: (StrokeSpeed) -> Unit,
    val setAutoPlay: (Boolean) -> Unit,
    val setAppearance: (Appearance) -> Unit,
    val setReminder: (Boolean) -> Unit,
)

private enum class Page(val title: String) {
    ROOT("Settings"),
    ABOUT("About"),
    CREDITS("Credits and licenses"),
    PRIVACY("Privacy"),
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SettingsSheet(settings: Settings, selection: List<String>, actions: SettingsActions, onClose: () -> Unit) {
    var page by rememberSaveable { mutableStateOf(Page.ROOT) }
    ModalBottomSheet(
        onDismissRequest = onClose,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = MaterialTheme.colorScheme.surfaceContainer,
    ) {
        BackHandler(page != Page.ROOT) { page = Page.ROOT }
        Row(Modifier.fillMaxWidth().padding(horizontal = 8.dp), verticalAlignment = Alignment.CenterVertically) {
            if (page != Page.ROOT) {
                IconButton({ page = Page.ROOT }) { Icon(Icons.AutoMirrored.Filled.ArrowBack, "Back") }
            }
            Text(
                page.title,
                style = MaterialTheme.typography.titleLarge,
                modifier = Modifier.weight(1f).padding(horizontal = 8.dp).semantics { heading() },
            )
            IconButton(onClose) { Icon(Icons.Filled.Close, "Close settings") }
        }
        when (page) {
            Page.ROOT -> Page { preferences(settings, selection, actions) { page = it } }
            Page.ABOUT -> About()
            Page.CREDITS -> Credits()
            Page.PRIVACY -> Privacy()
        }
    }
}

/** A scrolling page of the sheet. */
@Composable
private fun Page(content: LazyListScope.() -> Unit) {
    LazyColumn(Modifier.fillMaxWidth().fillMaxHeight(), content = content)
}

private fun LazyListScope.preferences(
    settings: Settings,
    selection: List<String>,
    actions: SettingsActions,
    open: (Page) -> Unit,
) {
    item { Header("Collection") }
    Schedule.COLLECTIONS.forEach { choice ->
        item(choice.id) {
            val selected = choice.id in selection
            Row(
                Modifier
                    .testTag(choice.id)
                    .toggleable(
                        value = selected,
                        // At least one collection stays selected.
                        enabled = !selected || selection.size > 1,
                        role = Role.Checkbox,
                    ) { on -> actions.setCollections(if (on) selection + choice.id else selection - choice.id) }
                    .row(),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(choice.name, Modifier.weight(1f))
                if (selected) Icon(Icons.Filled.Check, null, tint = MaterialTheme.colorScheme.primary)
            }
        }
    }
    item {
        ToggleRow("Include words in daily lessons", settings.includeWords, "dailyWords", actions.setIncludeWords)
        Footer(
            if (settings.includeWords) {
                "Lessons mix characters and words from every selected collection."
            } else {
                "Lessons mix characters from every selected collection."
            },
        )
    }
    item {
        Header("Playback")
        Segments("Stroke speed", StrokeSpeed.entries, settings.speed, { it.label }, actions.setSpeed)
        ToggleRow("Play strokes automatically", settings.autoPlay, "autoPlay", actions.setAutoPlay)
    }
    item {
        Header("Appearance")
        Segments("Appearance", Appearance.entries, settings.appearance, { it.label }, actions.setAppearance)
    }
    item { Reminder(settings.reminder, actions.setReminder) }
    item {
        HorizontalDivider(Modifier.padding(top = 16.dp))
        listOf(Page.ABOUT, Page.CREDITS, Page.PRIVACY).forEach { page ->
            Row(Modifier.clickable { open(page) }.row(), verticalAlignment = Alignment.CenterVertically) {
                Text(page.title, Modifier.weight(1f))
                Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null)
            }
        }
    }
}

/** Turning it on asks for permission first, and it stays off when that is refused. */
@Composable
private fun Reminder(on: Boolean, set: (Boolean) -> Unit) {
    val context = LocalContext.current
    var refused by rememberSaveable { mutableStateOf(false) }
    // Notifications may have been turned off in Android's settings since.
    var allowed by remember { mutableStateOf(ReminderScheduler.allowed(context)) }
    LifecycleResumeEffect(Unit) {
        allowed = ReminderScheduler.allowed(context)
        if (allowed) refused = false
        onPauseOrDispose {}
    }
    val prompt = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        allowed = granted && ReminderScheduler.allowed(context)
        refused = !allowed
        set(allowed)
    }
    val needsPermission = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
        ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) !=
        PackageManager.PERMISSION_GRANTED
    Header("Reminder")
    ToggleRow("Daily reminder", on && allowed, "dailyReminder") { turnOn ->
        when {
            !turnOn -> {
                refused = false
                set(false)
            }
            allowed -> set(true)
            needsPermission -> prompt.launch(Manifest.permission.POST_NOTIFICATIONS)
            else -> refused = true
        }
    }
    if (refused || (on && !allowed)) {
        Footer("Notifications for Meiri Hanzi are off in Android settings.")
        TextButton(
            {
                val notifications = Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                    .putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, context.packageName)
                context.startActivity(notifications)
            },
            Modifier.padding(horizontal = 12.dp),
        ) { Text("Open notification settings") }
    } else {
        Footer("At 6 PM with the day’s lesson, only on days you haven’t opened Meiri Hanzi. Android may deliver it a little later.")
    }
}

private fun Modifier.row() = fillMaxWidth().heightIn(min = 52.dp).padding(horizontal = 24.dp, vertical = 8.dp)

@Composable
private fun Header(text: String) {
    Text(
        text,
        style = MaterialTheme.typography.titleSmall,
        color = MaterialTheme.colorScheme.primary,
        modifier = Modifier.padding(start = 24.dp, end = 24.dp, top = 20.dp, bottom = 4.dp).semantics { heading() },
    )
}

@Composable
private fun Footer(text: String) {
    Text(
        text,
        style = MaterialTheme.typography.bodySmall,
        color = MaterialTheme.colorScheme.onSurfaceVariant,
        modifier = Modifier.padding(horizontal = 24.dp),
    )
}

@Composable
private fun ToggleRow(title: String, checked: Boolean, tag: String, onChange: (Boolean) -> Unit) {
    Row(
        Modifier.testTag(tag).toggleable(checked, role = Role.Switch, onValueChange = onChange).row(),
        horizontalArrangement = Arrangement.spacedBy(16.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(title, Modifier.weight(1f))
        Switch(checked, onCheckedChange = null)
    }
}

@Composable
private fun <T> Segments(name: String, choices: List<T>, selected: T, label: (T) -> String, onSelect: (T) -> Unit) {
    Column(Modifier.padding(horizontal = 24.dp, vertical = 8.dp)) {
        Text(name, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
            choices.forEachIndexed { index, choice ->
                SegmentedButton(
                    selected = choice == selected,
                    onClick = { onSelect(choice) },
                    shape = SegmentedButtonDefaults.itemShape(index, choices.size),
                ) { Text(label(choice), maxLines = 1) }
            }
        }
    }
}

private const val WEBSITE = "https://meiri-hanzi.veeso.dev/"
private const val REPOSITORY = "https://github.com/veeso/meiri-hanzi"

private fun LazyListScope.paragraph(text: String) {
    item { Text(text, Modifier.padding(horizontal = 24.dp, vertical = 8.dp)) }
}

private fun LazyListScope.link(title: String, url: String) {
    item {
        val uris = LocalUriHandler.current
        TextButton({ runCatching { uris.openUri(url) } }, Modifier.padding(horizontal = 12.dp)) { Text(title) }
    }
}

private fun Context.versionName(): String = packageManager.getPackageInfo(packageName, 0).versionName.orEmpty()

@Composable
private fun About() {
    val context = LocalContext.current
    val info = remember { context.packageManager.getPackageInfo(context.packageName, 0) }
    Page {
        paragraph("Meiri Hanzi 每日汉字")
        paragraph("Version ${info.versionName} (${info.longVersionCode})")
        paragraph("One simplified Chinese character each day.")
        link("Website", WEBSITE)
        link("Source code", REPOSITORY)
        paragraph("© 2026 veeso.dev di Christian Visintin")
    }
}

@Composable
private fun Privacy() {
    Page {
        paragraph(
            "Meiri Hanzi uses the date on your device to choose a lesson. Lessons, stroke diagrams and your " +
                "settings stay on this device and out of cloud backup. The app has no account, advertising, " +
                "analytics or tracking, and keeps no record of the characters you view. Speech uses your " +
                "device's text-to-speech engine with an installed Mandarin voice.",
        )
        paragraph("Daily reminders are scheduled on this device and shown by Android without a server.")
        link("Privacy policy", "${WEBSITE}privacy.html")
    }
}

/** A bundled data file to share with the license it travels under. */
private enum class Export(val file: String, val button: String, val assets: List<String>) {
    STROKES("meiri-hanzi-strokes.zip", "Save data and license", listOf("strokes.json", "ARPHICPL.TXT")),
    LESSONS("meiri-hanzi-lessons.zip", "Save lessons and license", listOf("lessons.json", "CC-BY-SA-4.0.txt")),
    WORDS("meiri-hanzi-words.zip", "Save word lessons and license", listOf("catalog.json", "CC-BY-SA-4.0.txt")),
}

private fun write(context: Context, export: Export, target: Uri) {
    val stream = checkNotNull(context.contentResolver.openOutputStream(target, "wt"))
    ZipOutputStream(stream).use { zip ->
        export.assets.forEach { name ->
            zip.putNextEntry(ZipEntry(name))
            context.assets.open(name).use { it.copyTo(zip) }
            zip.closeEntry()
        }
    }
}

@Composable
private fun Credits() {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var pending by rememberSaveable { mutableStateOf<Export?>(null) }
    // A cancelled picker returns no address and writes nothing.
    val picker = rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("application/zip")) { target ->
        val export = pending
        pending = null
        if (target != null && export != null) {
            scope.launch {
                val saved = withContext(Dispatchers.IO) { runCatching { write(context, export, target) }.isSuccess }
                Toast.makeText(context, if (saved) "Saved" else "Could not save the file", Toast.LENGTH_SHORT).show()
            }
        }
    }
    fun LazyListScope.export(export: Export) {
        item {
            TextButton(
                {
                    pending = export
                    runCatching { picker.launch(export.file) }
                },
                Modifier.padding(horizontal = 12.dp),
            ) { Text(export.button) }
        }
    }
    val notice by produceState("") { value = StrokeData.notice(context) ?: "Stroke data unavailable." }
    val texts by produceState(emptyMap<String, List<String>>()) {
        value = withContext(Dispatchers.IO) {
            listOf("LICENSE-Unicode.txt", "LICENSE-ofou-hsk.txt", "ARPHICPL.TXT", "CC-BY-SA-4.0.txt").associateWith { name ->
                context.assets.open(name).bufferedReader().use { it.readText() }.split("\n\n")
            }
        }
    }
    var open by rememberSaveable { mutableStateOf(emptySet<String>()) }
    fun LazyListScope.fullText(name: String) {
        texts[name].orEmpty().forEach { block ->
            item { Text(block, style = MaterialTheme.typography.bodySmall, modifier = Modifier.padding(horizontal = 24.dp, vertical = 4.dp)) }
        }
    }
    fun LazyListScope.disclosure(title: String, name: String) {
        item {
            TextButton({ open = if (name in open) open - name else open + name }, Modifier.padding(horizontal = 12.dp)) {
                Text(if (name in open) "Hide $title" else "Show $title")
            }
        }
        if (name in open) fullText(name)
    }
    val version = remember { context.versionName() }
    Page {
        paragraph("Meiri Hanzi is open source under the Mozilla Public License 2.0. Lesson data and artwork have separate terms.")
        link("Mozilla Public License 2.0", "https://www.mozilla.org/MPL/2.0/")
        link("Source code for version $version", "$REPOSITORY/tree/v$version")
        link("Third-party notices", "$REPOSITORY/blob/v$version/NOTICE.md")
        paragraph("Readings and meanings draw on Unihan. HSK levels come from chinesetest.cn via ofou/hsk. The mirror’s MIT license does not cover the official syllabus.")
        disclosure("Unicode License v3", "LICENSE-Unicode.txt")
        disclosure("ofou/hsk MIT license", "LICENSE-ofou-hsk.txt")
        item { HorizontalDivider() }
        link("Make Me a Hanzi", "https://github.com/skishore/makemeahanzi")
        paragraph(notice)
        paragraph("App store license terms do not apply to the stroke data. You may copy, modify and redistribute it under the Arphic Public License.")
        export(Export.STROKES)
        fullText("ARPHICPL.TXT")
        item { HorizontalDivider() }
        link("CC-CEDICT", "https://cc-cedict.org/wiki/")
        paragraph("We adapted common words from CC-CEDICT, maintained by MDBG and its contributors. These words and original lesson text by Meiri Hanzi contributors are shared under CC BY-SA 4.0. App store terms do not restrict this text.")
        export(Export.LESSONS)
        paragraph("Word lessons are a separate catalog. Its words, meanings and example sentences are shared under CC BY-SA 4.0. Its HSK levels follow the November 2025 vocabulary list, from the same source as above.")
        export(Export.WORDS)
        fullText("CC-BY-SA-4.0.txt")
    }
}
