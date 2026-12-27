// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi

import android.content.Intent
import android.net.Uri
import android.provider.Settings
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotDisplayed
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertIsOff
import androidx.compose.ui.test.assertIsOn
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.assertTextEquals
import androidx.compose.ui.test.hasScrollToNodeAction
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.isOff
import androidx.compose.ui.test.junit4.v2.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithContentDescription
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performImeAction
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performScrollToNode
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.test.performTextReplacement
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipeLeft
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import androidx.lifecycle.Lifecycle
import androidx.test.espresso.Espresso
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import androidx.work.WorkManager
import dev.veeso.meirihanzi.data.CharacterStrokes
import dev.veeso.meirihanzi.data.Preferences
import dev.veeso.meirihanzi.data.StrokeData
import dev.veeso.meirihanzi.reminder.ReminderWorker
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.util.Locale
import java.util.UUID
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TestRule
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class StudyTest {
    /** Set before the activity starts. */
    @get:Rule(order = 0)
    val clock = ClockRule()

    @get:Rule(order = 0)
    val notifications: TestRule = allowNotifications()

    @get:Rule(order = 1)
    val ui = createAndroidComposeRule<MainActivity>()

    /** The catalog loads off the main thread, which Compose does not wait for. */
    @Before fun waitForToday() {
        ui.waitUntil(30_000) { ui.onAllNodesWithTag("lessonCollection").fetchSemanticsNodes().isNotEmpty() }
    }

    @Test fun changeLessonAndRestoreSettings() {
        ui.onNodeWithText("吭声").assertIsDisplayed()
        ui.onNodeWithContentDescription("Settings").performClick()
        ui.onNodeWithTag("everyday").assertIsOn().assertIsNotEnabled()
        ui.onNodeWithTag("dailyWords").performScrollTo().assertIsOn().performClick()
        ui.onNodeWithText("Dark").performScrollTo().performClick()
        ui.onNodeWithContentDescription("Close settings").performClick()
        ui.activityRule.scenario.recreate()
        waitForToday()
        ui.onNodeWithTag("character").assertTextEquals("猎")
        ui.onNodeWithContentDescription("Settings").performClick()
        ui.onNodeWithTag("dailyWords").performScrollTo().assertIsOff()
        ui.onNodeWithText("Dark").performScrollTo().assertIsSelected()
    }

    @Test fun wordDrillDownAndBookmark() {
        ui.onNodeWithTag("tab-search").performClick()
        ui.onNodeWithTag("query").performTextInput("yinhang")
        ui.onNodeWithTag("query").performImeAction()
        ui.onNodeWithTag("result-银行").performClick()
        ui.onNodeWithContentDescription("Save lesson").performClick()
        ui.onNodeWithTag("component-1").performClick()
        ui.onNodeWithTag("component-card").performClick()
        ui.onNodeWithText("háng").assertExists()
        ui.onNodeWithTag("tab-saved").performClick()
        ui.onNodeWithTag("saved-银行").performClick()
        ui.onNodeWithContentDescription("Remove bookmark").performClick()
        ui.onNodeWithTag("component-card").assertExists()
        Espresso.pressBack()
        ui.onNodeWithTag("saved-银行").assertDoesNotExist()
    }

    @Test fun historyAcrossNewYear() {
        ui.onNodeWithTag("tab-history").performClick()
        ui.onNodeWithTag("date-2026-01-01").performClick()
        ui.onNodeWithContentDescription("Next day").assertIsNotEnabled()
        ui.onNodeWithTag("component-card").performTouchInput { swipeLeft() }
        ui.onNodeWithTag("component-1").assertIsSelected()
        ui.onNodeWithContentDescription("Previous day").performClick()
        ui.onNodeWithTag("lesson-date").assertTextEquals("December 31, 2025")
    }

    @Test fun externalOpenClearsLookup() {
        ui.onNodeWithTag("tab-search").performClick()
        ui.onNodeWithTag("query").performTextInput("hang")
        ui.activityRule.scenario.onActivity { activity ->
            activity.startActivity(
                Intent(Intent.ACTION_VIEW, Uri.parse("meirihanzi://today"))
                    .setPackage(activity.packageName)
                    .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            )
        }
        ui.onNodeWithTag("tab-today").assertIsSelected()
        ui.onNodeWithTag("tab-search").performClick()
        ui.onNodeWithText("Find a character or word").assertExists()
    }

    @Test fun historyStrokesFollowTheChosenCharacter() {
        ui.onNodeWithContentDescription("Settings").performClick()
        ui.onNodeWithTag("dailyWords").performScrollTo().performClick()
        ui.onNodeWithContentDescription("Close settings").performClick()
        ui.onNodeWithTag("tab-history").performClick()
        ui.onNodeWithTag("date-2026-01-01").performClick()
        assertStrokeCountOfShownCharacter()
        // Another collection puts another character on the same date while History stays open.
        ui.onNodeWithTag("tab-today").performClick()
        ui.onNodeWithContentDescription("Settings").performClick()
        ui.onNodeWithTag("hsk1").performScrollTo().performClick()
        ui.onNodeWithTag("everyday").performScrollTo().performClick()
        ui.onNodeWithContentDescription("Close settings").performClick()
        ui.onNodeWithTag("tab-history").performClick()
        assertStrokeCountOfShownCharacter()
    }

    @Test fun quickArrowTapsMoveOneDayEach() {
        ui.onNodeWithTag("tab-history").performClick()
        ui.onNodeWithTag("date-2026-01-01").performClick()
        ui.waitForIdle()
        // Each tap lands while the page is still turning from the one before.
        ui.mainClock.autoAdvance = false
        repeat(3) {
            ui.onNodeWithContentDescription("Previous day").performClick()
            ui.mainClock.advanceTimeBy(60)
        }
        ui.mainClock.autoAdvance = true
        ui.onNodeWithTag("lesson-date").assertTextEquals("December 29, 2025")
    }

    @Test fun reopenedHistoryStartsOnTheChosenDate() {
        ui.onNodeWithTag("tab-history").performClick()
        ui.onNodeWithTag("date-2026-01-01").performClick()
        repeat(3) { ui.onNodeWithContentDescription("Previous day").performClick() }
        ui.onNodeWithTag("lesson-date").assertTextEquals("December 29, 2025")
        ui.activityRule.scenario.recreate()
        ui.onNodeWithTag("lesson-date").assertTextEquals("December 29, 2025")
        Espresso.pressBack()
        // The first frames count, before a turn from another page could finish.
        ui.waitForIdle()
        ui.mainClock.autoAdvance = false
        ui.onNodeWithTag("date-2026-01-01").performClick()
        repeat(2) { ui.mainClock.advanceTimeByFrame() }
        ui.onNodeWithTag("lesson-date").assertTextEquals("January 1, 2026")
    }

    @Test fun automaticPlaybackWaitsForItsHistoryPage() = withAnimations {
        ui.onNodeWithContentDescription("Settings").performClick()
        ui.onNodeWithTag("dailyWords").performScrollTo().performClick()
        ui.onNodeWithTag("autoPlay").performScrollTo().performClick()
        ui.onNodeWithContentDescription("Close settings").performClick()
        ui.onNodeWithTag("tab-history").performClick()
        ui.onNodeWithTag("date-2026-01-01").performClick()
        // The turn composes December 30 in advance. Its strokes load in real time.
        ui.onNodeWithContentDescription("Previous day").performClick()
        ui.onNodeWithTag("lesson-date").assertTextEquals("December 31, 2025")
        ui.waitUntil(30_000) { ui.onAllNodesWithContentDescription("Replay stroke order").fetchSemanticsNodes().isNotEmpty() }
        Thread.sleep(1_000)
        ui.mainClock.advanceTimeBy(20_000)

        ui.mainClock.autoAdvance = false
        ui.onNodeWithContentDescription("Previous day").performClick()
        ui.mainClock.advanceTimeBy(1_000)
        ui.onNodeWithTag("lesson-date").assertTextEquals("December 30, 2025")
        ui.waitUntil(5_000) {
            ui.mainClock.advanceTimeByFrame()
            ui.onAllNodesWithContentDescription("Pause").fetchSemanticsNodes().isNotEmpty()
        }
        // The learner's pause outlasts leaving the tab and a new activity.
        ui.onNodeWithContentDescription("Pause").performClick()
        ui.mainClock.autoAdvance = true
        ui.onNodeWithTag("tab-today").performClick()
        ui.onNodeWithTag("tab-history").performClick()
        ui.onNodeWithContentDescription("Play stroke order").assertExists()
        ui.activityRule.scenario.recreate()
        ui.onNodeWithContentDescription("Play stroke order").assertExists()
    }

    @Test fun finishedWritingKeepsTheDate() {
        ui.onNodeWithContentDescription("Settings").performClick()
        ui.onNodeWithTag("dailyWords").performScrollTo().performClick()
        ui.onNodeWithContentDescription("Close settings").performClick()
        ui.onNodeWithTag("tab-history").performClick()
        ui.onNodeWithTag("date-2026-01-01").performClick()
        val strokes = shownStrokes()
        ui.onNodeWithText("Practice writing").performScrollTo().performClick()
        for (median in strokes.medians) {
            ui.onNodeWithTag("writing").performTouchInput {
                fun at(i: Int) = Offset(median[i] * width / 1024, (900 - median[i + 1]) * height / 1024)
                down(at(0))
                for (i in 2 until median.size step 2) moveTo(at(i))
                up()
            }
        }
        val count = strokes.medians.size
        ui.onNodeWithTag("practiceCount").assertTextEquals("Complete · $count of $count strokes")
        ui.onNodeWithTag("writing").performTouchInput { swipeLeft() }
        ui.onNodeWithTag("lesson-date").assertTextEquals("January 1, 2026")
    }

    @Test fun quickCollectionTapsAllCount() {
        ui.onNodeWithContentDescription("Settings").performClick()
        tapTogether("hsk1", "hsk2")
        awaitCollections("everyday,hsk1,hsk2")
        ui.onNodeWithTag("hsk1").assertIsOn()
        ui.onNodeWithTag("hsk2").assertIsOn()
        tapTogether("everyday", "hsk1", "hsk2")
        // The last one cannot be turned off, however quick the taps.
        awaitCollections("hsk2")
        ui.waitUntil(5_000) { ui.onAllNodes(hasTestTag("hsk1") and isOff()).fetchSemanticsNodes().isNotEmpty() }
        ui.onNodeWithTag("hsk2").assertIsOn().assertIsNotEnabled()
    }

    @Test fun failedSaveIsReported() {
        withStorageReadOnly {
            ui.onNodeWithContentDescription("Save lesson").performClick()
            ui.waitUntil(5_000) { ui.onAllNodesWithText("Change not saved").fetchSemanticsNodes().isNotEmpty() }
            ui.onNodeWithText("OK").performClick()
            ui.onNodeWithContentDescription("Save lesson").assertExists()
        }
        ui.onNodeWithContentDescription("Save lesson").performClick()
        ui.waitUntil(5_000) {
            ui.onAllNodesWithContentDescription("Remove bookmark").fetchSemanticsNodes().isNotEmpty()
        }
    }

    @Test fun visitSurvivesAFailedSave() {
        withStorageReadOnly {
            ui.activityRule.scenario.moveToState(Lifecycle.State.STARTED)
            clock.set("2026-01-02T12:00")
            ui.activityRule.scenario.moveToState(Lifecycle.State.RESUMED)
            ui.waitUntil(5_000) { ui.onAllNodesWithText("January 2, 2026").fetchSemanticsNodes().isNotEmpty() }
            // The visit has tried to save by the time a later edit reports its own failure.
            ui.onNodeWithContentDescription("Save lesson").performClick()
            ui.waitUntil(5_000) { ui.onAllNodesWithText("Change not saved").fetchSemanticsNodes().isNotEmpty() }
        }
    }

    @Test fun onlyLessonChoicesMoveTheReminder() {
        // The first launch turned the reminder on.
        eventually("the reminder") { reminderWork().size == 1 }
        ui.waitForIdle()
        val before = reminderWork()
        ui.onNodeWithContentDescription("Save lesson").performClick()
        eventually("the bookmark") { saved().bookmarks.isNotEmpty() }
        ui.onNodeWithContentDescription("Settings").performClick()
        ui.onNodeWithTag("autoPlay").performScrollTo().performClick()
        eventually("automatic playback") { saved().autoPlay }
        // Replacing the work would follow the save on another thread.
        Thread.sleep(1_000)
        assertEquals(before, reminderWork())
        ui.onNodeWithTag("dailyWords").performScrollTo().performClick()
        eventually("a new reminder") { reminderWork().let { it.size == 1 && it != before } }
    }

    @Test fun nextDayStartsAtTheTop() {
        ui.onNodeWithContentDescription("Settings").performClick()
        ui.onNodeWithTag("dailyWords").performScrollTo().performClick()
        ui.onNodeWithContentDescription("Close settings").performClick()
        shownStrokes()
        ui.onNodeWithTag("exampleSentence").performScrollTo()
        ui.onNodeWithTag("lesson-date").assertIsNotDisplayed()
        // The same day keeps its place.
        returnOn("2026-01-01")
        ui.onNodeWithTag("lesson-date").assertIsNotDisplayed()
        returnOn("2026-01-02")
        ui.onNodeWithTag("lesson-date").assertTextEquals("January 2, 2026").assertIsDisplayed()
    }

    @Test fun nextWordStartsOnItsFirstCharacter() {
        ui.onNodeWithTag("component-1").performClick()
        ui.onNodeWithTag("component-1").assertIsSelected()
        returnOn("2026-01-03")
        ui.onNodeWithTag("lesson-date").assertTextEquals("January 3, 2026")
        ui.onNodeWithTag("component-0").assertIsSelected()
    }

    @Test fun reopenedLessonStartsAtTheTop() {
        ui.onNodeWithTag("tab-search").performClick()
        ui.onNodeWithTag("query").performTextInput("行")
        ui.onNodeWithTag("query").performImeAction()
        shownStrokes()
        ui.onNodeWithTag("exampleSentence").performScrollTo()
        ui.onNodeWithTag("character").assertIsNotDisplayed()
        // Another tab and a new activity keep the place of a lesson that stays open.
        ui.onNodeWithTag("tab-today").performClick()
        ui.onNodeWithTag("tab-search").performClick()
        ui.onNodeWithTag("character").assertIsNotDisplayed()
        ui.activityRule.scenario.recreate()
        ui.onNodeWithTag("character").assertIsNotDisplayed()
        ui.onNodeWithContentDescription("Back").performClick()
        ui.onNodeWithTag("query").performImeAction()
        ui.onNodeWithTag("character").assertIsDisplayed()
    }

    @Test fun prefixSubmitRequiresExactSpelling() {
        ui.onNodeWithTag("tab-search").performClick()
        val field = ui.onNodeWithTag("query")
        field.performTextInput("一丝")
        field.performImeAction()
        ui.onNodeWithTag("result-一丝不苟").assertIsDisplayed()
        field.performTextReplacement("苹果")
        ui.onNodeWithTag("result-苹果汁").assertIsDisplayed()
        field.performImeAction()
        ui.onNodeWithTag("wordSpelling").assertTextEquals("苹果")
        ui.onNodeWithContentDescription("Back").performClick()
        ui.onNodeWithTag("result-苹果").assertIsDisplayed()
    }

    @Test fun keyboardLeavesTheLastResultInReach() = withKeyboard {
        ui.onNodeWithTag("tab-search").performClick()
        ui.onNodeWithTag("query").performClick()
        // A trailing space commits the word on Android 10's keyboard without closing it.
        ui.onNodeWithTag("query").performTextInput("xue ")
        ui.waitUntil(20_000) { keyboardHeight() > 0 }
        ui.onNode(hasScrollToNodeAction()).performScrollToNode(hasTestTag("result-靴子"))
        val result = ui.onNodeWithTag("result-靴子").assertIsDisplayed().fetchSemanticsNode()
        val bottom = result.positionInWindow.y + result.size.height
        val window = ui.activity.window.decorView.height
        val keyboard = keyboardHeight()
        assertTrue("The keyboard must still be open", keyboard > 0)
        assertTrue("$bottom is behind the keyboard", bottom <= window - keyboard)
    }

    @Test fun onlyHanziUsesChineseForms() {
        assertChineseForms("吭声")
        ui.onNodeWithTag("tab-search").performClick()
        assertChineseForms()
        // Android 10's keyboard keeps composing a bare word, which shows no result. A trailing space commits it.
        ui.onNodeWithTag("query").performTextInput("zhi ")
        assertChineseForms("之")
        ui.onNodeWithTag("query").performTextReplacement("行")
        assertChineseForms("行")
        ui.onNodeWithTag("query").performImeAction()
        shownStrokes()
        assertChineseForms("旅行")
    }

    /** Leaves the app and comes back at noon on [date]. */
    private fun returnOn(date: String) {
        ui.activityRule.scenario.moveToState(Lifecycle.State.STARTED)
        clock.set("${date}T12:00")
        ui.activityRule.scenario.moveToState(Lifecycle.State.RESUMED)
        // The new day's lessons come from another thread.
        val shown = LocalDate.parse(date).format(DateTimeFormatter.ofPattern("MMMM d, yyyy", Locale.US))
        ui.waitUntil(5_000) { ui.onAllNodesWithText(shown).fetchSemanticsNodes().isNotEmpty() }
        ui.waitForIdle()
    }

    /** Without a Chinese locale Android draws Hanzi as the device's languages do, such as in Japanese forms. */
    private fun assertChineseForms(vararg expected: String) {
        val shown = ui.onAllNodes(SemanticsMatcher.keyIsDefined(SemanticsActions.GetTextLayoutResult), useUnmergedTree = true)
            .fetchSemanticsNodes()
            .flatMap { node ->
                buildList { ui.runOnUiThread { node.config[SemanticsActions.GetTextLayoutResult].action!!(this) } }
            }
            .map { it.layoutInput }
        expected.forEach { text -> assertTrue("$text is not shown", shown.any { it.text.text == text }) }
        shown.forEach { input ->
            input.text.forEachIndexed { index, char ->
                val locale = input.text.spanStyles
                    .lastOrNull { index in it.start until it.end && it.item.localeList != null }?.item?.localeList
                    ?: input.style.localeList
                // The punctuation of a Chinese sentence goes with its Hanzi.
                val chinese = Character.UnicodeScript.of(char.code) == Character.UnicodeScript.HAN || char in "，。？！"
                assertEquals("$char in ${input.text}", if (chinese) "zh-Hans-CN" else null, locale?.first()?.toLanguageTag())
            }
        }
    }

    private fun keyboardHeight(): Int = ui.runOnUiThread {
        ViewCompat.getRootWindowInsets(ui.activity.window.decorView)!!.getInsets(WindowInsetsCompat.Type.ime()).bottom
    }

    /** Emulators with a hardware keyboard hide the one on screen. */
    private fun withKeyboard(block: () -> Unit) = withSetting("secure", "show_ime_with_hard_keyboard", "1", block)

    private val context = InstrumentationRegistry.getInstrumentation().targetContext

    private fun saved() = runBlocking { Preferences(context).state.first() }

    private fun reminderWork(): List<UUID> = WorkManager.getInstance(context)
        .getWorkInfosByTag(ReminderWorker::class.java.name).get().filter { !it.state.isFinished }.map { it.id }

    /** Taps every collection before the screen can react to the first tap. */
    private fun tapTogether(vararg collections: String) {
        val taps = collections.map {
            ui.onNodeWithTag(it).fetchSemanticsNode().config[SemanticsActions.OnClick].action!!
        }
        ui.runOnUiThread { taps.forEach { it() } }
    }

    private fun awaitCollections(expected: String) {
        runCatching { ui.waitUntil(5_000) { saved().collections == expected } }
        assertEquals(expected, saved().collections)
        ui.waitForIdle()
    }

    /** Makes every settings write fail, as full storage does. */
    private fun withStorageReadOnly(block: () -> Unit) {
        // The first launch saves the reminder and its dates.
        eventually("the first launch") { saved().pendingReminders.isNotEmpty() }
        val folder = context.filesDir.resolve("datastore")
        assertTrue(folder.setWritable(false))
        try {
            block()
        } finally {
            folder.setWritable(true)
        }
    }

    /** The build turns animations off for the tests, and automatic playback with them. */
    private fun withAnimations(block: () -> Unit) =
        withSetting("global", Settings.Global.ANIMATOR_DURATION_SCALE, "1", block)

    private fun withSetting(table: String, name: String, value: String, block: () -> Unit) {
        val before = if (table == "global") {
            Settings.Global.getString(context.contentResolver, name)
        } else {
            Settings.Secure.getString(context.contentResolver, name)
        }
        shell("settings put $table $name $value")
        try {
            block()
        } finally {
            shell(if (before == null) "settings delete $table $name" else "settings put $table $name $before")
        }
    }

    /** The bundled strokes of the character in the practice square. */
    private fun shownStrokes(): CharacterStrokes {
        ui.waitUntil(30_000) { ui.onAllNodesWithText("Practice writing").fetchSemanticsNodes().isNotEmpty() }
        val character = ui.onNodeWithTag("character").fetchSemanticsNode()
            .config[SemanticsProperties.Text].single().text
        return runBlocking { StrokeData.strokes(context, character)!! }
    }

    private fun assertStrokeCountOfShownCharacter() {
        val count = shownStrokes().outlines.size
        ui.onNodeWithText("Stroke $count of $count").assertExists()
    }
}
