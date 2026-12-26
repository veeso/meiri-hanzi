// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi

import android.Manifest
import android.content.Intent
import android.net.Uri
import android.os.Build
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertIsOff
import androidx.compose.ui.test.assertIsOn
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.assertTextEquals
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performImeAction
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipeLeft
import androidx.test.espresso.Espresso
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import androidx.test.rule.GrantPermissionRule
import dev.veeso.meirihanzi.data.AppClock
import dev.veeso.meirihanzi.data.CharacterStrokes
import dev.veeso.meirihanzi.data.StrokeData
import java.time.Clock
import java.time.LocalDate
import java.time.ZoneId
import kotlinx.coroutines.runBlocking
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.rules.ExternalResource
import org.junit.rules.TestRule
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class StudyTest {
    /** Noon on January 1, 2026, the first day of every schedule, before the activity starts. */
    @get:Rule(order = 0)
    val clock = object : ExternalResource() {
        override fun before() {
            val zone = ZoneId.systemDefault()
            val noon = LocalDate.of(2026, 1, 1).atTime(12, 0).atZone(zone).toInstant()
            AppClock.fixed = Clock.fixed(noon, zone)
        }
    }

    /** Keeps the first launch's notification prompt off the screen. */
    @get:Rule(order = 0)
    val notifications: TestRule = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
        GrantPermissionRule.grant(Manifest.permission.POST_NOTIFICATIONS)
    } else {
        // Before Android 13 there is no permission to grant, and no prompt.
        TestRule { base, _ -> base }
    }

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

    /** The bundled strokes of the character in the practice square. */
    private fun shownStrokes(): CharacterStrokes {
        ui.waitUntil(30_000) { ui.onAllNodesWithText("Practice writing").fetchSemanticsNodes().isNotEmpty() }
        val character = ui.onNodeWithTag("character").fetchSemanticsNode()
            .config[SemanticsProperties.Text].single().text
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        return runBlocking { StrokeData.strokes(context, character)!! }
    }

    private fun assertStrokeCountOfShownCharacter() {
        val count = shownStrokes().outlines.size
        ui.onNodeWithText("Stroke $count of $count").assertExists()
    }
}
